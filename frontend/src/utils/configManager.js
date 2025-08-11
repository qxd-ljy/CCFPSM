/**
 * Claude 代理商管理器 - 配置管理工具
 * 调用后端API，与命令行脚本共享数据
 */

// 本地缓存键名（仅用于健康检查缓存）
const CONFIG_KEYS = {
  HEALTH_CACHE: 'claude_proxy_health_cache'
}

class ConfigManager {
  constructor() {
    // 后端API基础URL
    this.API_BASE = 'http://localhost:3000/api'
    // 健康检查配置
    this.HEALTH_CHECK_TIMEOUT = 30000 // 30秒超时
    this.HEALTH_CACHE_DURATION = 300000 // 5分钟缓存
  }

  /**
   * 调用后端API的通用方法
   */
  async apiCall(endpoint, options = {}) {
    const url = `${this.API_BASE}${endpoint}`
    const defaultOptions = {
      headers: {
        'Content-Type': 'application/json',
      },
    }

    try {
      const response = await fetch(url, { ...defaultOptions, ...options })
      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.error || `HTTP ${response.status}`)
      }

      return data
    } catch (error) {
      console.error('API调用失败:', error)
      throw error
    }
  }

  /**
   * 检测操作系统
   */
  detectOS() {
    const userAgent = navigator.userAgent.toLowerCase()
    if (userAgent.includes('win')) return 'windows'
    if (userAgent.includes('mac')) return 'macos'
    if (userAgent.includes('linux')) return 'linux'
    return 'unknown'
  }

  /**
   * 获取重新加载配置的说明
   */
  getReloadInstructions() {
    const os = this.detectOS()
    
    if (os === 'windows') {
      return `请重新启动终端或运行以下命令使配置生效:
  重启 Git Bash 或 PowerShell 终端`
    } else if (os === 'macos') {
      return `请重新启动终端或运行以下命令使配置生效:
  source ~/.bashrc   # 对于 bash 用户
  source ~/.zshrc    # 对于 zsh 用户
  source ~/.bash_profile  # 对于 macOS bash 用户`
    } else {
      return `请重新启动终端或运行以下命令使配置生效:
  source ~/.bashrc   # 对于 bash 用户
  source ~/.zshrc    # 对于 zsh 用户`
    }
  }

  /**
   * 加载所有供应商
   */
  async loadProviders() {
    try {
      const result = await this.apiCall('/providers')
      // 解析命令行输出，提取供应商信息
      return this.parseProvidersOutput(result.data)
    } catch (error) {
      console.error('加载供应商配置失败:', error)
      return []
    }
  }

  /**
   * 解析命令行输出为供应商数组
   */
  parseProvidersOutput(output) {
    try {
      // 如果后端返回JSON格式，直接解析
      if (typeof output === 'object' && Array.isArray(output)) {
        return output
      }

      // 如果是字符串，需要解析命令行输出
      if (typeof output === 'string') {
        // 根据CCFPSM.sh list命令的实际输出格式解析
        // 实际输出格式：
        // 已配置的代理商:
        //   test-claude - https://api.anthropic.com - sk-ant-test-token...

        const lines = output.split('\n').filter(line => line.trim())
        const providers = []

        for (const line of lines) {
          // 跳过标题行和空行
          if (line.includes('已配置的代理商') || line.includes('暂无配置') || !line.trim()) {
            continue
          }

          // 解析供应商行，格式如: "  test-claude - https://api.anthropic.com - sk-ant-test-token..."
          const trimmedLine = line.trim()
          const parts = trimmedLine.split(' - ')

          if (parts.length >= 3) {
            const name = parts[0].trim()
            const baseUrl = parts[1].trim()
            const tokenPart = parts[2].trim()

            // 根据token格式判断是auth_token还是api_key
            let auth_token = '';
            let api_key = '';
            
            if (tokenPart.startsWith('sk-ant-api03-')) {
              api_key = tokenPart;
            } else {
              auth_token = tokenPart;
            }

            providers.push({
              name: name,
              auth_token: auth_token,
              api_key: api_key,
              base_url: baseUrl,
              is_current: false // 需要单独查询当前供应商
            })
          }
        }

        return providers
      }

      // 默认返回空数组
      return []
    } catch (error) {
      console.error('解析供应商输出失败:', error)
      return []
    }
  }

  /**
   * 获取当前使用的供应商
   */
  async getCurrentProvider() {
    try {
      const result = await this.apiCall('/current')
      return this.parseCurrentOutput(result.data)
    } catch (error) {
      console.error('获取当前供应商失败:', error)
      return null
    }
  }

  /**
   * 解析当前供应商输出
   */
  parseCurrentOutput(output) {
    // 根据CCFPSM.sh current命令的输出格式解析
    if (typeof output === 'object') {
      return output
    }
    return null
  }

  /**
   * 设置当前使用的供应商
   */
  async setCurrentProvider(name) {
    try {
      const result = await this.apiCall(`/providers/${name}/switch`, {
        method: 'POST'
      })

      // 处理后端返回的数据
      let configScript = ''
      
      if (result.data) {
        if (typeof result.data === 'string') {
          // 如果是字符串，清理ANSI颜色代码
          const cleanData = result.data.replace(/\u001b\[[0-9;]*m/g, '')
          
          // 提取关键信息
          const lines = cleanData.split('\n').filter(line => line.trim())
          const providerLine = lines.find(line => line.includes('已切换到代理商:'))
          const baseUrlLine = lines.find(line => line.includes('BASE_URL:'))
          const tokenLine = lines.find(line => line.includes('AUTH_TOKEN:') || line.includes('API_KEY:'))

          // 格式化配置信息
          configScript = [
            providerLine || '切换成功',
            baseUrlLine || '',
            tokenLine || ''
          ].filter(line => line).join('\n')
        } else if (typeof result.data === 'object') {
          // 如果是对象，格式化显示
          if (result.data.switch_output) {
            configScript = result.data.switch_output.replace(/\u001b\[[0-9;]*m/g, '')
          } else {
            configScript = `已切换到供应商: ${name}\n切换成功`
          }
        }
      }

      const reloadInstructions = `请重新启动终端或运行以下命令使配置生效：

source ~/.CCFPSM/global_env.sh`

      return {
        success: true,
        message: result.message || '供应商切换成功',
        configScript: configScript || `已切换到供应商: ${name}`,
        reload_instructions: reloadInstructions,
        data: result.data
      }
    } catch (error) {
      console.error('切换供应商失败:', error)
      return { success: false, message: error.message || '切换供应商失败' }
    }
  }

  /**
   * 清除当前供应商设置
   */
  async clearCurrentProvider() {
    // 这个功能现在通过后端API实现
    // 暂时不实现，因为CCFPSM可能没有clear命令
    console.warn('clearCurrentProvider 功能暂未实现')
  }

  /**
   * 添加供应商
   */
  async addProvider(name, baseUrl, authToken = '', apiKey = '') {
    try {
      const result = await this.apiCall('/providers', {
        method: 'POST',
        body: JSON.stringify({
          name,
          base_url: baseUrl,
          auth_token: authToken,
          api_key: apiKey
        })
      })

      return { success: true, message: result.message || '供应商添加成功' }
    } catch (error) {
      console.error('添加供应商失败:', error)
      return { success: false, message: error.message || '添加供应商失败' }
    }
  }

  /**
   * 更新供应商
   */
  async updateProvider(name, baseUrl, authToken = '', apiKey = '') {
    try {
      const result = await this.apiCall(`/providers/${name}`, {
        method: 'PUT',
        body: JSON.stringify({
          base_url: baseUrl,
          auth_token: authToken,
          api_key: apiKey
        })
      })

      return { success: true, message: result.message || '供应商更新成功' }
    } catch (error) {
      console.error('更新供应商失败:', error)
      return { success: false, message: error.message || '更新供应商失败' }
    }
  }

  /**
   * 删除供应商
   */
  async removeProvider(name) {
    try {
      const result = await this.apiCall(`/providers/${name}`, {
        method: 'DELETE'
      })

      return { success: true, message: result.message || '供应商删除成功' }
    } catch (error) {
      console.error('删除供应商失败:', error)
      return { success: false, message: error.message || '删除供应商失败' }
    }
  }

  /**
   * 删除所有供应商
   */
  async deleteAllProviders() {
    try {
      const result = await this.apiCall('/providers/all', {
        method: 'DELETE'
      })

      return { success: true, message: result.message || '成功删除所有供应商' }
    } catch (error) {
      console.error('删除所有供应商失败:', error)
      return { success: false, message: error.message || '删除所有供应商失败' }
    }
  }

  /**
   * 切换供应商
   */
  async switchProvider(name) {
    try {
      const result = await this.setCurrentProvider(name)
      return result
    } catch (error) {
      console.error('切换供应商失败:', error)
      return { success: false, message: error.message || '切换供应商失败' }
    }
  }

  /**
   * 生成配置脚本
   */
  generateConfigScript(token, baseUrl) {
    return `# 将以下内容添加到您的 shell 配置文件中
export ANTHROPIC_AUTH_TOKEN="${token}"
export ANTHROPIC_BASE_URL="${baseUrl}"`
  }

  /**
   * 获取当前代理商信息
   */
  async getCurrentProviderInfo() {
    try {
      const result = await this.apiCall('/current')
      
      if (result.success && result.data) {
        return { success: true, data: result.data }
      } else {
        return { success: true, data: null, message: result.message || '未设置代理商' }
      }
    } catch (error) {
      console.error('获取当前代理商信息失败:', error)
      return { success: false, error: error.message }
    }
  }

  /**
   * 获取系统信息
   */
  getSystemInfo() {
    // 返回静态系统信息，因为现在使用后端API
    const systemInfo = {
      os_type: this.detectOS(),
      config_dir: '~/.CCFPSM',
      reload_instructions: this.getReloadInstructions()
    }

    return { success: true, data: systemInfo }
  }

  /**
   * 导出配置
   */
  async exportConfig() {
    try {
      const providers = await this.loadProviders()
      const current = await this.getCurrentProvider()

      return {
        providers: providers.map(({ is_current, ...provider }) => provider),
        current,
        exported_at: new Date().toISOString()
      }
    } catch (error) {
      console.error('导出配置失败:', error)
      return {
        providers: [],
        current: null,
        exported_at: new Date().toISOString()
      }
    }
  }

  /**
   * 导入配置
   */
  importConfig(config) {
    try {
      if (!config.providers || !Array.isArray(config.providers)) {
        return { success: false, message: '配置格式无效' }
      }

      this.saveProviders(config.providers)

      if (config.current) {
        this.setCurrentProvider(config.current)
      }

      return { success: true, message: '配置导入成功' }
    } catch (error) {
      return { success: false, message: '导入配置失败: ' + error.message }
    }
  }

  // =============================================================================
  // 健康检查功能
  // =============================================================================

  /**
   * 检查单个供应商的健康状态
   */
  async checkProviderHealth(name) {
    if (!name) {
      return { success: false, message: '请提供供应商名称' }
    }

    try {
      const providers = await this.loadProviders()

      if (!Array.isArray(providers)) {
        return { success: false, message: '无法加载供应商列表' }
      }

      const provider = providers.find(p => p.name === name)

      if (!provider) {
        return { success: false, message: `供应商 '${name}' 不存在` }
      }

      // 检查缓存
      const cachedResult = this.getCachedHealth(name)
      if (cachedResult) {
        return {
          success: true,
          data: {
            ...cachedResult,
            cached: true,
            age: Math.floor((Date.now() - cachedResult.timestamp) / 1000)
          }
        }
      }

      // 执行健康检查 - 调用后端API来执行真正的命令行操作
      const startTime = Date.now()
      try {
        const healthResult = await this.apiCall(`/providers/${name}/health`)
        const endTime = Date.now()
        const responseTime = endTime - startTime

        const result = {
          name: provider.name,
          url: provider.base_url,
          status: healthResult.success ? 'healthy' : 'unhealthy',
          responseTime,
          details: healthResult.message || healthResult.data,
          timestamp: Date.now(),
          cached: false
        }

        // 缓存结果
        this.cacheHealthResult(name, result)

        return { success: true, data: result }
      } catch (error) {
        const result = {
          name: provider.name,
          url: provider.base_url,
          status: 'unhealthy',
          responseTime: Date.now() - startTime,
          details: error.message,
          timestamp: Date.now(),
          cached: false
        }

        // 缓存失败结果
        this.cacheHealthResult(name, result)

        return { success: true, data: result }
      }
    } catch (error) {
      console.error('健康检查失败:', error)
      return { success: false, message: error.message || '健康检查失败' }
    }
  }

  /**
   * 检查所有供应商的健康状态
   */
  async checkAllProvidersHealth() {
    try {
      const providers = await this.loadProviders()

      if (!Array.isArray(providers) || providers.length === 0) {
        return { success: true, data: { results: [], summary: { total: 0, healthy: 0, unhealthy: 0 } } }
      }

    const results = []
    let healthy = 0
    let unhealthy = 0

    // 并发检查所有供应商（限制并发数）
    const checkPromises = providers.map(async (provider, index) => {
      // 添加延迟避免同时发送太多请求
      await new Promise(resolve => setTimeout(resolve, index * 500))

      const result = await this.checkProviderHealth(provider.name)
      if (result.success) {
        results.push(result.data)
        if (result.data.status === 'healthy') {
          healthy++
        } else {
          unhealthy++
        }
      }
    })

    await Promise.all(checkPromises)

    const summary = {
      total: providers.length,
      healthy,
      unhealthy
    }

      return { success: true, data: { results, summary } }
    } catch (error) {
      console.error('批量健康检查失败:', error)
      return { success: false, message: error.message || '批量健康检查失败' }
    }
  }



  /**
   * 缓存健康检查结果
   */
  cacheHealthResult(name, result) {
    try {
      const cache = this.getHealthCache()
      cache[name] = result
      localStorage.setItem(CONFIG_KEYS.HEALTH_CACHE, JSON.stringify(cache))
    } catch (error) {
      console.warn('缓存健康检查结果失败:', error)
    }
  }

  /**
   * 获取缓存的健康状态
   */
  getCachedHealth(name) {
    try {
      const cache = this.getHealthCache()
      const cached = cache[name]

      if (!cached) return null

      const age = Date.now() - cached.timestamp
      if (age > this.HEALTH_CACHE_DURATION) {
        // 缓存过期，删除
        delete cache[name]
        localStorage.setItem(CONFIG_KEYS.HEALTH_CACHE, JSON.stringify(cache))
        return null
      }

      return cached
    } catch (error) {
      console.warn('获取缓存健康状态失败:', error)
      return null
    }
  }

  /**
   * 获取健康检查缓存
   */
  getHealthCache() {
    try {
      return JSON.parse(localStorage.getItem(CONFIG_KEYS.HEALTH_CACHE) || '{}')
    } catch (error) {
      return {}
    }
  }

  /**
   * 清除健康检查缓存
   */
  clearHealthCache() {
    localStorage.removeItem(CONFIG_KEYS.HEALTH_CACHE)
  }

  /**
   * 格式化响应时间
   */
  formatResponseTime(ms) {
    if (ms < 1000) {
      return `${ms}ms`
    } else {
      return `${(ms / 1000).toFixed(2)}s`
    }
  }
}

export default new ConfigManager()
