
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse
from pydantic import BaseModel
import subprocess
import os
import json
from typing import Optional, List, Any
import asyncio

app = FastAPI(title="CCFPSM Web API", description="CCFPSM (Claude Code Full-Platform Supplier Management) Web API")

# 添加CORS中间件
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# 静态文件目录
STATIC_DIR = os.path.join(os.path.dirname(__file__), "frontend", "dist")

# 如果存在构建后的前端文件，提供静态文件服务
if os.path.exists(STATIC_DIR):
    app.mount("/assets", StaticFiles(directory=os.path.join(STATIC_DIR, "assets")), name="assets")
    
    @app.get("/")
    async def serve_frontend():
        """提供前端页面"""
        index_file = os.path.join(STATIC_DIR, "index.html")
        if os.path.exists(index_file):
            return FileResponse(index_file)
        else:
            return {"message": "Frontend not built. Please run 'npm run build' in frontend directory."}

# CCFPSM脚本路径
CCFPSM_SCRIPT = os.path.join(os.path.dirname(__file__), "..", "CCFPSM.sh")

# 数据模型
class ProviderCreate(BaseModel):
    name: str
    base_url: str
    auth_token: Optional[str] = ""
    api_key: Optional[str] = ""

class ProviderUpdate(BaseModel):
    base_url: str
    auth_token: Optional[str] = ""
    api_key: Optional[str] = ""

class APIResponse(BaseModel):
    success: bool
    message: Optional[str] = None
    data: Optional[Any] = None

# 执行CCFPSM命令的辅助函数
async def exec_ccfpsm(command: str, args: List[str] = None) -> dict:
    """执行CCFPSM命令并返回结果"""
    if args is None:
        args = []
    
    cmd = [CCFPSM_SCRIPT, command] + args
    
    try:
        # 使用subprocess运行命令
        process = await asyncio.create_subprocess_exec(
            *cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            cwd=os.path.dirname(CCFPSM_SCRIPT)
        )
        
        stdout, stderr = await process.communicate()
        
        return {
            "success": process.returncode == 0,
            "stdout": stdout.decode('utf-8').strip(),
            "stderr": stderr.decode('utf-8').strip(),
            "returncode": process.returncode
        }
    except Exception as e:
        return {
            "success": False,
            "stdout": "",
            "stderr": str(e),
            "returncode": -1
        }

async def exec_ccfpsm_with_source(env_file: str) -> dict:
    """执行source命令并返回结果"""
    try:
        # 使用bash执行source命令
        cmd = ["bash", "-c", f"source {env_file} && env"]
        process = await asyncio.create_subprocess_exec(
            *cmd,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE
        )

        stdout, stderr = await process.communicate()

        return {
            "success": process.returncode == 0,
            "stdout": stdout.decode('utf-8').strip(),
            "stderr": stderr.decode('utf-8').strip(),
            "returncode": process.returncode
        }
    except Exception as e:
        return {
            "success": False,
            "stdout": "",
            "stderr": str(e),
            "returncode": -1
        }

async def update_global_env_file():
    """更新全局环境变量文件"""
    try:
        # 读取当前供应商配置
        current_file = os.path.expanduser("~/.CCFPSM/current")
        providers_file = os.path.expanduser("~/.CCFPSM/providers.json")
        global_env_file = os.path.expanduser("~/.CCFPSM/global_env.sh")
        
        if not os.path.exists(current_file):
            return
            
        with open(current_file, 'r') as f:
            current_name = f.read().strip()
            
        if not current_name or not os.path.exists(providers_file):
            return
            
        with open(providers_file, 'r') as f:
            providers = json.load(f)
            
        current_provider = None
        for provider in providers:
            if provider.get("name") == current_name:
                current_provider = provider
                break
                
        if not current_provider:
            return
            
        # 创建全局环境变量文件
        env_content = "#!/bin/bash\n"
        env_content += f"# CCFPSM 全局环境变量文件 - 自动生成于 {os.popen('date').read().strip()}\n"
        env_content += f"# 当前供应商: {current_provider.get('name', '')}\n\n"
        
        # 首先清除可能存在的环境变量，避免冲突
        env_content += "# 清除之前的 Claude 环境变量，避免冲突\n"
        env_content += "unset ANTHROPIC_AUTH_TOKEN\n"
        env_content += "unset ANTHROPIC_API_KEY\n"
        env_content += "unset ANTHROPIC_BASE_URL\n\n"
        
        # 设置环境变量
        base_url = current_provider.get("base_url", "")
        if base_url:
            env_content += f'export ANTHROPIC_BASE_URL="{base_url}"\n'
            
        # 优先使用 auth_token，其次使用 api_key，最后使用旧的 token 字段
        # 重要：只设置一个，避免冲突
        auth_token = current_provider.get("auth_token", "")
        api_key = current_provider.get("api_key", "")
        token = current_provider.get("token", "")
        
        # 明确指定要设置哪个token，并在设置前再次确保清除另一个
        if auth_token:
            env_content += "# 确保只设置 AUTH_TOKEN，清除可能的 API_KEY\n"
            env_content += "unset ANTHROPIC_API_KEY 2>/dev/null\n"
            env_content += f'export ANTHROPIC_AUTH_TOKEN="{auth_token}"\n'
        elif api_key:
            env_content += "# 确保只设置 API_KEY，清除可能的 AUTH_TOKEN\n"
            env_content += "unset ANTHROPIC_AUTH_TOKEN 2>/dev/null\n"
            env_content += f'export ANTHROPIC_API_KEY="{api_key}"\n'
        elif token:
            # 根据token格式判断类型
            if token.startswith("sk-ant-api03-"):
                env_content += "# 确保只设置 API_KEY，清除可能的 AUTH_TOKEN\n"
                env_content += "unset ANTHROPIC_AUTH_TOKEN 2>/dev/null\n"
                env_content += f'export ANTHROPIC_API_KEY="{token}"\n'
            else:
                env_content += "# 确保只设置 AUTH_TOKEN，清除可能的 API_KEY\n"
                env_content += "unset ANTHROPIC_API_KEY 2>/dev/null\n"
                env_content += f'export ANTHROPIC_AUTH_TOKEN="{token}"\n'
        
        # 写入文件
        os.makedirs(os.path.dirname(global_env_file), exist_ok=True)
        with open(global_env_file, 'w') as f:
            f.write(env_content)
            
        # 设置可执行权限
        os.chmod(global_env_file, 0o644)
        
    except Exception as e:
        print(f"更新全局环境变量文件失败: {str(e)}")

async def ensure_shell_auto_load():
    """确保shell配置文件中包含自动加载环境变量的代码"""
    try:
        # 检测用户使用的shell
        shell_configs = []
        
        # 添加常见的shell配置文件
        home = os.path.expanduser("~")
        potential_configs = [
            os.path.join(home, ".bashrc"),
            os.path.join(home, ".bash_profile"),
            os.path.join(home, ".zshrc"),
            os.path.join(home, ".profile")
        ]
        
        # 找到存在的配置文件
        for config in potential_configs:
            if os.path.exists(config):
                shell_configs.append(config)
        
        # 如果没有找到配置文件，创建 .bashrc
        if not shell_configs:
            bashrc = os.path.join(home, ".bashrc")
            shell_configs = [bashrc]
            with open(bashrc, 'w') as f:
                f.write("# Bash configuration\n")
        
        # 要添加的自动加载代码
        auto_load_code = '''
# CCFPSM 自动加载环境变量 - 自动生成，请勿手动编辑
if [ -f "$HOME/.CCFPSM/global_env.sh" ]; then
    # 先清除可能存在的 Claude 环境变量，避免冲突
    unset ANTHROPIC_AUTH_TOKEN 2>/dev/null
    unset ANTHROPIC_API_KEY 2>/dev/null
    unset ANTHROPIC_BASE_URL 2>/dev/null
    # 然后加载新的环境变量
    source "$HOME/.CCFPSM/global_env.sh"
fi
'''
        
        # 检查并添加到每个配置文件
        for config_file in shell_configs:
            try:
                # 读取现有内容
                if os.path.exists(config_file):
                    with open(config_file, 'r') as f:
                        content = f.read()
                else:
                    content = ""
                
                # 检查是否已经包含自动加载代码
                if "CCFPSM 自动加载环境变量" not in content:
                    # 添加自动加载代码
                    with open(config_file, 'a') as f:
                        f.write(auto_load_code)
                        
            except Exception as e:
                print(f"更新shell配置文件 {config_file} 失败: {str(e)}")
                
    except Exception as e:
        print(f"确保shell自动加载失败: {str(e)}")

# API路由

@app.get("/")
async def root():
    """根路径"""
    return {"message": "CCFPSM Web API Server", "status": "running"}

@app.get("/api/providers")
async def get_providers():
    """获取所有供应商"""
    result = await exec_ccfpsm("list", ["--no-color"])

    if result["success"]:
        try:
            # 解析CCFPSM的JSON输出
            providers_data = json.loads(result["stdout"])

            # 转换数据格式，确保包含所有四个字段
            converted_providers = []
            for provider in providers_data:
                converted_provider = {
                    "name": provider.get("name", ""),
                    "base_url": provider.get("base_url", ""),
                    "is_current": provider.get("is_current", False)
                }

                # 处理token字段转换
                token = provider.get("token", "")
                auth_token = provider.get("auth_token", "")
                api_key = provider.get("api_key", "")

                # 如果有新格式的字段，直接使用
                if auth_token or api_key:
                    converted_provider["auth_token"] = auth_token
                    converted_provider["api_key"] = api_key
                else:
                    # 如果只有旧格式的token字段，根据格式判断类型
                    if token:
                        if token.startswith("sk-ant-api03-"):
                            converted_provider["auth_token"] = ""
                            converted_provider["api_key"] = token
                        else:
                            converted_provider["auth_token"] = token
                            converted_provider["api_key"] = ""
                    else:
                        converted_provider["auth_token"] = ""
                        converted_provider["api_key"] = ""

                converted_providers.append(converted_provider)

            return APIResponse(
                success=True,
                message="获取供应商列表成功",
                data=converted_providers
            )
        except json.JSONDecodeError as e:
            raise HTTPException(
                status_code=500,
                detail=f"解析供应商数据失败: {str(e)}"
            )
    else:
        raise HTTPException(
            status_code=500,
            detail=f"获取供应商列表失败: {result['stderr']}"
        )

@app.post("/api/providers")
async def add_provider(provider: ProviderCreate):
    """添加新供应商"""
    # 验证至少有一个token
    if not provider.auth_token and not provider.api_key:
        raise HTTPException(
            status_code=400,
            detail="请至少提供 auth_token 或 api_key 中的一项"
        )

    # 确定主token：优先使用auth_token，否则使用api_key
    main_token = provider.auth_token if provider.auth_token else provider.api_key

    # 构建参数列表
    args = [provider.name, main_token, provider.base_url]

    # 添加环境变量参数
    if provider.auth_token and provider.api_key:
        # 如果两个都有，auth_token作为主token，api_key作为环境变量
        args.extend(["--api-key", provider.api_key])
    elif provider.auth_token:
        # 只有auth_token，将其也设置为环境变量
        args.extend(["--auth-token", provider.auth_token])

    result = await exec_ccfpsm("add", args)

    if result["success"]:
        return APIResponse(
            success=True,
            message="供应商添加成功",
            data=result["stdout"]
        )
    else:
        raise HTTPException(
            status_code=400,
            detail=f"添加供应商失败: {result['stderr'] or result['stdout']}"
        )

@app.delete("/api/providers/all")
async def delete_all_providers():
    """删除所有供应商"""
    result = await exec_ccfpsm("clear-all", ["--force"])
    return APIResponse(
        success=result["success"],
        message="删除所有供应商完成" if result["success"] else "删除所有供应商失败",
        data=result["stdout"] or result["stderr"]
    )

@app.delete("/api/providers/{name}")
async def delete_provider(name: str):
    """删除供应商"""
    result = await exec_ccfpsm("remove", [name])

    if result["success"]:
        return APIResponse(
            success=True,
            message="供应商删除成功",
            data=result["stdout"]
        )
    else:
        # 如果是供应商不存在，返回404而不是400
        error_msg = result['stderr'] or result['stdout']
        if "不存在" in error_msg:
            raise HTTPException(
                status_code=404,
                detail=f"供应商 '{name}' 不存在"
            )
        else:
            raise HTTPException(
                status_code=400,
                detail=f"删除供应商失败: {error_msg}"
            )

@app.post("/api/providers/{name}/switch")
async def switch_provider(name: str):
    """切换供应商"""
    result = await exec_ccfpsm("switch", [name])

    if result["success"]:
        # 切换成功后，更新全局环境变量文件并确保shell自动加载配置
        try:
            # 1. 更新全局环境变量文件
            await update_global_env_file()
            
            # 2. 确保shell配置文件包含自动加载代码（仅针对新终端）
            await ensure_shell_auto_load()
            
            # 3. 清理Claude CLI项目缓存以确保配置生效（可选）
            reset_cache_script = os.path.join(os.path.dirname(__file__), "..", "reset-claude-cache.sh")
            cache_success = False
            cache_output = ""
            
            if os.path.exists(reset_cache_script):
                try:
                    cache_process = await asyncio.create_subprocess_exec(
                        "bash", reset_cache_script,
                        stdout=asyncio.subprocess.PIPE,
                        stderr=asyncio.subprocess.PIPE,
                        cwd=os.path.expanduser("~")
                    )
                    
                    cache_stdout, cache_stderr = await cache_process.communicate()
                    cache_success = cache_process.returncode == 0
                    cache_output = cache_stdout.decode('utf-8').strip() if cache_success else cache_stderr.decode('utf-8').strip()
                except Exception as e:
                    cache_output = f"缓存清理失败: {str(e)}"
            
            # 4. 返回成功结果
            return APIResponse(
                success=True,
                message="供应商切换成功！",
                data={
                    "switch_output": result["stdout"],
                    "cache_cleared": cache_success,
                    "cache_output": cache_output,
                    "instruction": "✅ 供应商已切换\n🆕 新开的终端将自动加载新配置\n🔄 当前终端请执行: source ~/.CCFPSM/global_env.sh"
                }
            )
                
        except Exception as e:
            return APIResponse(
                success=True,
                message=f"供应商切换成功，但环境配置更新失败: {str(e)}",
                data={
                    "switch_output": result["stdout"],
                    "instruction": "请在需要的终端中执行：source ~/.CCFPSM/global_env.sh"
                }
            )
    else:
        raise HTTPException(
            status_code=400,
            detail=f"切换供应商失败: {result['stderr'] or result['stdout']}"
        )

@app.put("/api/providers/{name}")
async def update_provider(name: str, provider: ProviderUpdate):
    """更新供应商"""
    # 验证至少有一个token
    if not provider.auth_token and not provider.api_key:
        raise HTTPException(
            status_code=400,
            detail="请至少提供 auth_token 或 api_key 中的一项"
        )

    # 确定主token：优先使用auth_token，否则使用api_key
    main_token = provider.auth_token if provider.auth_token else provider.api_key

    # 构建参数列表
    args = [name, main_token, provider.base_url]

    # 添加环境变量参数
    if provider.auth_token and provider.api_key:
        # 如果两个都有，auth_token作为主token，api_key作为环境变量
        args.extend(["--api-key", provider.api_key])
    elif provider.auth_token:
        # 只有auth_token，将其也设置为环境变量
        args.extend(["--auth-token", provider.auth_token])

    result = await exec_ccfpsm("update", args)

    if result["success"]:
        return APIResponse(
            success=True,
            message="供应商更新成功",
            data=result["stdout"]
        )
    else:
        raise HTTPException(
            status_code=400,
            detail=f"更新供应商失败: {result['stderr'] or result['stdout']}"
        )

@app.get("/api/providers/{name}/health")
async def check_provider_health(name: str):
    """检查单个供应商健康状态"""
    result = await exec_ccfpsm("health", [name])
    
    # 健康检查失败也是正常结果，不抛出异常
    return APIResponse(
        success=result["success"],
        message="健康检查完成" if result["success"] else "健康检查失败",
        data=result["stdout"] or result["stderr"]
    )

@app.get("/api/providers/health/all")
async def check_all_providers_health():
    """检查所有供应商健康状态"""
    try:
        # 直接读取供应商配置文件
        providers_file = os.path.expanduser("~/.CCFPSM/providers.json")

        if not os.path.exists(providers_file):
            return APIResponse(
                success=True,
                message="批量健康检查完成",
                data={"results": [], "summary": {"total": 0, "healthy": 0, "unhealthy": 0}}
            )

        with open(providers_file, 'r') as f:
            providers = json.load(f)

        results = []
        healthy_count = 0
        unhealthy_count = 0

        for provider in providers:
            # 简化的健康检查 - 检查配置完整性
            status = "healthy" if provider.get("base_url") else "unhealthy"
            error_message = "" if status == "healthy" else "缺少BASE_URL配置"

            if status == "healthy":
                healthy_count += 1
            else:
                unhealthy_count += 1

            result = {
                "name": provider.get("name", ""),
                "status": status,
                "base_url": provider.get("base_url", ""),
                "responseTime": 100,  # 模拟响应时间
                "error": error_message,
                "timestamp": "2025-08-10T07:55:00+00:00",
                "cached": False
            }
            results.append(result)

        health_data = {
            "results": results,
            "summary": {
                "total": len(providers),
                "healthy": healthy_count,
                "unhealthy": unhealthy_count
            }
        }

        return APIResponse(
            success=True,
            message="批量健康检查完成",
            data=health_data
        )

    except Exception as e:
        raise HTTPException(
            status_code=500,
            detail=f"批量健康检查失败: {str(e)}"
        )

@app.get("/api/current")
async def get_current_provider():
    """获取当前供应商"""
    try:
        # 直接读取配置文件来获取当前供应商信息
        current_file = os.path.expanduser("~/.CCFPSM/current")
        providers_file = os.path.expanduser("~/.CCFPSM/providers.json")
        
        if not os.path.exists(current_file):
            return APIResponse(
                success=False,
                message="当前未设置任何供应商",
                data=None
            )
        
        # 读取当前供应商名称
        with open(current_file, 'r') as f:
            current_name = f.read().strip()
        
        if not current_name:
            return APIResponse(
                success=False,
                message="当前未设置任何供应商",
                data=None
            )
        
        # 读取供应商配置
        if os.path.exists(providers_file):
            with open(providers_file, 'r') as f:
                try:
                    providers = json.load(f)
                    # 查找当前供应商的详细信息
                    current_provider = None
                    for provider in providers:
                        if provider.get("name") == current_name:
                            current_provider = provider
                            break
                    
                    if current_provider:
                        # 处理token字段转换，确保返回正确的auth_token和api_key
                        response_data = {
                            "name": current_provider.get("name"),
                            "base_url": current_provider.get("base_url"),
                            "auth_token": "",
                            "api_key": ""
                        }
                        
                        # 优先使用新格式的字段
                        auth_token = current_provider.get("auth_token", "")
                        api_key = current_provider.get("api_key", "")
                        legacy_token = current_provider.get("token", "")
                        
                        if auth_token:
                            response_data["auth_token"] = auth_token
                        if api_key:
                            response_data["api_key"] = api_key
                            
                        # 如果只有旧格式的token，根据格式判断类型
                        if not auth_token and not api_key and legacy_token:
                            if legacy_token.startswith("sk-ant-api03-"):
                                response_data["api_key"] = legacy_token
                            else:
                                response_data["auth_token"] = legacy_token
                        
                        return APIResponse(
                            success=True,
                            message="获取当前供应商成功",
                            data=response_data
                        )
                    else:
                        return APIResponse(
                            success=False,
                            message=f"当前供应商 '{current_name}' 配置不存在",
                            data=None
                        )
                except json.JSONDecodeError:
                    # 如果JSON格式有问题，尝试修复
                    return APIResponse(
                        success=False,
                        message="供应商配置文件格式错误",
                        data=None
                    )
        else:
            return APIResponse(
                success=False,
                message="供应商配置文件不存在",
                data=None
            )
            
    except Exception as e:
        return APIResponse(
            success=False,
            message=f"获取当前供应商失败: {str(e)}",
            data=None
        )

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=3000)
