<template>
  <div id="app">
    <!-- 头部 -->
    <div class="header">
      <h1>🤖 CCFPSM - Claude Code Full-Platform Supplier Management</h1>
      <p>轻松管理您的 Claude API 供应商配置</p>
    </div>
    
    <!-- 主要内容 -->
    <div class="container">
      <!-- 当前状态卡片 -->
      <el-card class="status-card" shadow="hover">
        <template #header>
          <div style="display: flex; align-items: center;">
            <el-icon style="margin-right: 8px;"><Monitor /></el-icon>
            <span>当前状态</span>
            <el-button 
              type="text" 
              @click="refreshData" 
              style="margin-left: auto;"
              :loading="loading">
              <el-icon><Refresh /></el-icon>
              刷新
            </el-button>
          </div>
        </template>
        
        <div v-if="currentProvider">
          <p><strong>当前供应商:</strong> {{ currentProvider.name }}</p>
          <p><strong>基础URL:</strong> {{ currentProvider.base_url }}</p>
          <p>
            <span v-if="currentProvider.auth_token"><strong>AUTH_TOKEN:</strong> {{ currentProvider.auth_token.substring(0, 20) }}...</span>
            <span v-if="currentProvider.api_key"><strong>API_KEY:</strong> {{ currentProvider.api_key.substring(0, 20) }}...</span>
            <span v-if="!currentProvider.auth_token && !currentProvider.api_key">无token配置</span>
          </p>

          <!-- 当前供应商健康状态 -->
          <div style="margin-top: 15px;">
            <el-button
              type="info"
              size="small"
              @click="checkCurrentProviderHealth"
              :loading="healthChecking === currentProvider.name">
              <el-icon><Monitor /></el-icon>
              检查健康状态
            </el-button>

            <!-- 健康状态显示 -->
            <div v-if="currentProviderHealth" style="margin-top: 10px;">
              <el-tag
                :type="currentProviderHealth.status === 'healthy' ? 'success' : 'danger'"
                size="small">
                {{ currentProviderHealth.status === 'healthy' ? '✓ 健康' : '✗ 不健康' }}
              </el-tag>
              <span style="margin-left: 10px; font-size: 12px; color: #666;">
                响应时间: {{ formatResponseTime(currentProviderHealth.responseTime) }}
                <span v-if="currentProviderHealth.cached"> (缓存)</span>
              </span>
            </div>
          </div>
        </div>
        <div v-else>
          <el-alert
            title="未设置供应商"
            type="warning"
            description="请添加并切换到一个供应商"
            show-icon
            :closable="false">
          </el-alert>
        </div>
      </el-card>
      
      <!-- 代理商列表 -->
      <el-card class="provider-card" shadow="hover">
        <template #header>
          <div style="display: flex; align-items: center; justify-content: space-between;">
            <div style="display: flex; align-items: center;">
              <el-icon style="margin-right: 8px;"><List /></el-icon>
              <span>供应商列表 ({{ providers.length }})</span>
            </div>
            <div>
              <el-button
                type="primary"
                size="small"
                @click="showAddDialog">
                <el-icon><Plus /></el-icon>
                添加供应商
              </el-button>
              <el-button
                type="success"
                size="small"
                @click="showBatchAddDialog">
                <el-icon><Plus /></el-icon>
                批量添加
              </el-button>
              <el-button
                type="info"
                size="small"
                @click="checkAllProvidersHealth"
                :loading="healthCheckingAll">
                <el-icon><Monitor /></el-icon>
                批量检查
              </el-button>
              <el-button
                type="warning"
                size="small"
                @click="clearHealthCache">
                清除缓存
              </el-button>
              <el-button
                type="success"
                size="small"
                @click="exportConfig">
                <el-icon><Download /></el-icon>
                导出配置
              </el-button>
              <el-button
                type="warning"
                size="small"
                @click="showImportDialog">
                <el-icon><Upload /></el-icon>
                导入配置
              </el-button>
              <el-button
                type="danger"
                size="small"
                @click="showDeleteAllConfirm"
                :disabled="providers.length === 0"
                :loading="deletingAll">
                <el-icon><Delete /></el-icon>
                一键删除
              </el-button>
            </div>
          </div>
        </template>
        
        <div v-if="providers.length === 0">
          <el-empty description="暂无供应商配置">
            <el-button type="primary" @click="showAddDialog">添加第一个供应商</el-button>
          </el-empty>
        </div>
        
        <div v-else>
          <div 
            v-for="provider in providers" 
            :key="provider.name"
            class="provider-item"
            :class="{ 'current-provider': provider.is_current }">
            
            <div class="provider-info">
              <h4>
                <el-icon v-if="provider.is_current" style="color: #67c23a; margin-right: 5px;">
                  <Star />
                </el-icon>
                {{ provider.name }}
                <el-tag v-if="provider.is_current" type="success" size="small" style="margin-left: 10px;">
                  当前使用
                </el-tag>

                <!-- 健康状态标签 -->
                <el-tag
                  v-if="providerHealthStatus[provider.name]"
                  :type="providerHealthStatus[provider.name].status === 'healthy' ? 'success' : 'danger'"
                  size="small"
                  style="margin-left: 10px;">
                  {{ providerHealthStatus[provider.name].status === 'healthy' ? '✓ 健康' : '✗ 不健康' }}
                </el-tag>
              </h4>
              <p>{{ provider.base_url }}</p>
              <p>
                <span v-if="provider.auth_token"><strong>AUTH_TOKEN:</strong> {{ provider.auth_token.substring(0, 20) }}...</span>
                <span v-if="provider.api_key"><strong>API_KEY:</strong> {{ provider.api_key.substring(0, 20) }}...</span>
                <span v-if="!provider.auth_token && !provider.api_key">无token配置</span>
              </p>

              <!-- 健康状态详情 -->
              <div v-if="providerHealthStatus[provider.name]" style="margin-top: 8px; font-size: 12px; color: #666;">
                <span>响应时间: {{ formatResponseTime(providerHealthStatus[provider.name].responseTime) }}</span>
                <span v-if="providerHealthStatus[provider.name].cached"> (缓存)</span>
                <span v-if="providerHealthStatus[provider.name].age"> - {{ providerHealthStatus[provider.name].age }}秒前</span>
              </div>
            </div>
            
            <div class="provider-actions">
              <el-button
                type="info"
                size="small"
                @click="checkProviderHealth(provider.name)"
                :loading="healthChecking === provider.name">
                健康检查
              </el-button>

              <el-button
                v-if="!provider.is_current"
                type="primary"
                size="small"
                @click="switchProvider(provider.name)"
                :loading="switching === provider.name">
                切换
              </el-button>

              <el-button
                type="warning"
                size="small"
                @click="editProvider(provider)">
                编辑
              </el-button>

              <el-button
                type="danger"
                size="small"
                @click="deleteProvider(provider.name)">
                删除
              </el-button>
            </div>
          </div>
        </div>
      </el-card>
      

    </div>
    

    
    <!-- 添加/编辑对话框 -->
    <el-dialog
      v-model="dialogVisible"
      :title="editMode ? '编辑供应商' : '添加供应商'"
      width="600px"
      :style="{ minHeight: '500px' }"
      destroy-on-close>
      
      <el-form :model="form" label-width="180px" style="padding: 20px 0;">
        <el-form-item label="名称" required>
          <el-input 
            v-model="form.name" 
            placeholder="例如: official, backup"
            :disabled="editMode">
          </el-input>
        </el-form-item>
        
        <el-form-item label="BASE_URL" required>
          <el-input
            v-model="form.base_url"
            placeholder="https://api.anthropic.com">
          </el-input>
        </el-form-item>

        <el-form-item>
          <template #label>
            <span>API_KEY <span style="color: #909399; font-size: 13px; margin-left: 4px;">(选填)</span></span>
          </template>
          <el-input
            v-model="form.api_key"
            type="password"
            show-password
            placeholder="sk-ant-api03-... (可选)">
          </el-input>
        </el-form-item>

        <el-form-item style="margin-bottom: 30px;">
          <template #label>
            <span>AUTH_TOKEN <span style="color: #909399; font-size: 13px; margin-left: 4px;">(选填)</span></span>
          </template>
          <el-input
            v-model="form.auth_token"
            type="password"
            show-password
            placeholder="sk-ant-api03-... (可选)">
          </el-input>
        </el-form-item>

        <el-alert
          title="注意区分 API_KEY 和 AUTH_TOKEN"
          type="warning"
          :closable="false"
          style="margin-top: 25px; margin-bottom: 15px;">
          <p style="margin: 8px 0;">API_KEY 和 AUTH_TOKEN 是两个不同的环境变量，请根据您的API供应商要求填写相应字段。</p>
          <p style="margin: 8px 0; font-weight: bold;">必须至少填写其中一项！</p>
        </el-alert>
      </el-form>
      
      <template #footer>
        <span class="dialog-footer">
          <el-button @click="dialogVisible = false">取消</el-button>
          <el-button 
            type="primary" 
            @click="submitForm"
            :loading="submitting">
            {{ editMode ? '更新' : '添加' }}
          </el-button>
        </span>
      </template>
    </el-dialog>

    <!-- 批量添加对话框 -->
    <el-dialog
      v-model="batchAddDialogVisible"
      title="批量添加供应商"
      width="800px">

      <div style="margin-bottom: 15px;">
        <el-alert
          title="批量添加说明"
          type="info"
          :closable="false">
          <p>支持灵活的格式，包容性强：</p>
          <p><strong>批量格式：</strong> 每个供应商用空行分隔，包含：</p>
          <ul style="margin: 5px 0; padding-left: 20px;">
            <li>第一行：供应商名称</li>
            <li>第二行：ANTHROPIC_BASE_URL=...</li>
            <li>第三行：ANTHROPIC_API_KEY=... （可选）</li>
            <li>第四行：ANTHROPIC_AUTH_TOKEN=... （可选）</li>
          </ul>
          <p style="color: #666; font-size: 12px; margin-top: 10px;">说明：格式包容性强，不必严格按顺序，有相应字段即可自动识别</p>
        </el-alert>
      </div>

      <el-form>
        <el-form-item label="供应商信息">
          <el-input
            v-model="batchAddText"
            type="textarea"
            :rows="10"
            placeholder="请粘贴供应商信息，每行一个...">
          </el-input>
        </el-form-item>

        <el-form-item>
          <el-button
            type="info"
            size="small"
            @click="parseBatchAddText">
            <el-icon><View /></el-icon>
            预览解析结果
          </el-button>
        </el-form-item>

        <div v-if="parsedProviders.length > 0">
          <el-divider content-position="left">解析结果 ({{ parsedProviders.length }} 个供应商)</el-divider>
          <div style="max-height: 200px; overflow-y: auto;">
            <el-table :data="parsedProviders" size="small">
              <el-table-column prop="name" label="名称" width="120" />
              <el-table-column prop="base_url" label="BASE_URL" width="200" />
              <el-table-column prop="auth_token" label="AUTH_TOKEN" width="150">
                <template #default="scope">
                  {{ scope.row.auth_token ? scope.row.auth_token.substring(0, 15) + '...' : '-' }}
                </template>
              </el-table-column>
              <el-table-column prop="api_key" label="API_KEY" width="150">
                <template #default="scope">
                  {{ scope.row.api_key ? scope.row.api_key.substring(0, 15) + '...' : '-' }}
                </template>
              </el-table-column>
            </el-table>
          </div>
        </div>
      </el-form>

      <template #footer>
        <span class="dialog-footer">
          <el-button @click="batchAddDialogVisible = false">取消</el-button>
          <el-button
            type="primary"
            @click="submitBatchAdd"
            :loading="batchSubmitting"
            :disabled="parsedProviders.length === 0">
            批量添加 ({{ parsedProviders.length }})
          </el-button>
        </span>
      </template>
    </el-dialog>

    <!-- 导入配置对话框 -->
    <el-dialog 
      v-model="importDialogVisible" 
      title="导入配置"
      width="600px">
      
      <el-upload
        class="upload-demo"
        drag
        :auto-upload="false"
        :on-change="handleFileChange"
        :file-list="fileList"
        accept=".json">
        <el-icon class="el-icon--upload"><UploadFilled /></el-icon>
        <div class="el-upload__text">
          将配置文件拖到此处，或<em>点击上传</em>
        </div>
        <template #tip>
          <div class="el-upload__tip">
            只能上传 JSON 格式的配置文件
          </div>
        </template>
      </el-upload>
      
      <template #footer>
        <span class="dialog-footer">
          <el-button @click="importDialogVisible = false">取消</el-button>
          <el-button 
            type="primary" 
            @click="importConfig"
            :loading="importing">
            导入
          </el-button>
        </span>
      </template>
    </el-dialog>

    <!-- 配置脚本对话框 -->
    <el-dialog
      v-model="configScriptDialogVisible"
      width="580px"
      :show-close="true">

      <template #header>
        <div style="display: flex; align-items: center; gap: 12px; padding: 4px 0;">
          <div style="width: 40px; height: 40px; background: linear-gradient(135deg, #3b82f6 0%, #1d4ed8 100%); border-radius: 10px; display: flex; align-items: center; justify-content: center; box-shadow: 0 2px 8px rgba(59, 130, 246, 0.3);">
            <span style="color: white; font-size: 20px;">🎉</span>
          </div>
          <span style="font-size: 18px; font-weight: 600; color: #1e293b;">配置更新完成</span>
        </div>
      </template>

      <div style="padding: 8px;">
        <!-- 配置信息卡片 -->
        <div style="background: linear-gradient(135deg, #eff6ff 0%, #dbeafe 100%);
                    border: 1px solid #bfdbfe;
                    border-radius: 12px;
                    padding: 20px;
                    margin-bottom: 20px;
                    box-shadow: 0 1px 3px rgba(59, 130, 246, 0.1);">
          <div style="display: flex; align-items: center; gap: 8px; margin-bottom: 16px;">
            <div style="width: 32px; height: 32px; background: #3b82f6; border-radius: 8px; display: flex; align-items: center; justify-content: center;">
              <span style="color: white; font-size: 16px;">✓</span>
            </div>
            <span style="font-size: 16px; font-weight: 600; color: #1e40af;">切换成功</span>
          </div>
          <div style="background: white;
                      border-radius: 8px;
                      padding: 16px;
                      font-family: 'SF Mono', 'Monaco', 'Consolas', monospace;
                      font-size: 13px;
                      line-height: 1.5;
                      color: #374151;
                      border: 1px solid #e5e7eb;
                      white-space: pre-line;">{{ configScriptContent }}</div>
        </div>

        <!-- 使用说明卡片 -->
        <div style="background: linear-gradient(135deg, #f0fdf4 0%, #dcfce7 100%);
                    border: 1px solid #bbf7d0;
                    border-radius: 12px;
                    padding: 20px;
                    box-shadow: 0 1px 3px rgba(34, 197, 94, 0.1);">
          <div style="display: flex; align-items: center; gap: 8px; margin-bottom: 16px;">
            <div style="width: 32px; height: 32px; background: #22c55e; border-radius: 8px; display: flex; align-items: center; justify-content: center;">
              <span style="color: white; font-size: 16px;">→</span>
            </div>
            <span style="font-size: 16px; font-weight: 600; color: #15803d;">下一步</span>
          </div>
          <div style="color: #374151; font-size: 14px; line-height: 1.6; margin-bottom: 12px;">
            请在终端中执行以下命令使配置立即生效（或者新开一个终端）：
          </div>
          <div style="background: white;
                      border-radius: 8px;
                      padding: 12px 16px;
                      font-family: 'SF Mono', 'Monaco', 'Consolas', monospace;
                      font-size: 13px;
                      color: #059669;
                      border: 1px solid #d1fae5;
                      font-weight: 500;">source ~/.CCFPSM/global_env.sh</div>
        </div>
      </div>

      <template #footer>
        <div style="text-align: center; padding: 8px 0;">
          <el-button
            type="primary"
            @click="configScriptDialogVisible = false"
            style="padding: 8px 24px; font-size: 14px; border-radius: 6px;">
            我知道了
          </el-button>
        </div>
      </template>
    </el-dialog>

    <!-- 健康检查结果对话框 -->
    <HealthCheckDialog
      v-model="healthDialogVisible"
      :results="healthDialogResults"
      :summary="healthDialogSummary"
      :loading="healthDialogLoading"
      @refresh="refreshHealthDialog" />
  </div>
</template>

<script>
import { ref, reactive, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Monitor, Plus, Download, Upload, View, Delete, Star, List, Refresh, UploadFilled } from '@element-plus/icons-vue'
import configManager from './utils/configManager.js'
import HealthCheckDialog from './components/HealthCheckDialog.vue'

export default {
  name: 'App',
  components: {
    Monitor,
    Plus,
    Download,
    Upload,
    View,
    Delete,
    Star,
    List,
    Refresh,
    UploadFilled,
    HealthCheckDialog
  },
  setup() {
    // 响应式数据
    const providers = ref([])
    const currentProvider = ref(null)
    const systemInfo = ref(null)
    const loading = ref(false)
    const switching = ref(null)
    const submitting = ref(false)
    const importing = ref(false)
    const dialogVisible = ref(false)
    const importDialogVisible = ref(false)
    const editMode = ref(false)

    // 批量添加相关
    const batchAddDialogVisible = ref(false)
    const batchAddText = ref('')
    const parsedProviders = ref([])
    const batchSubmitting = ref(false)
    const lastConfigScript = ref('')
    const fileList = ref([])

    // 配置脚本对话框相关
    const configScriptDialogVisible = ref(false)
    const configScriptContent = ref('')

    // 健康检查相关状态
    const healthChecking = ref(null) // 当前正在检查的供应商名称
    const healthCheckingAll = ref(false) // 是否正在检查所有供应商
    const providerHealthStatus = ref({}) // 供应商健康状态缓存
    const deletingAll = ref(false) // 是否正在删除所有供应商
    const currentProviderHealth = ref(null) // 当前供应商健康状态

    // 健康检查对话框相关
    const healthDialogVisible = ref(false)
    const healthDialogResults = ref([])
    const healthDialogSummary = ref(null)
    const healthDialogLoading = ref(false)

    const form = reactive({
      name: '',
      base_url: '',
      auth_token: '',
      api_key: ''
    })

    // 方法
    const refreshData = async () => {
      loading.value = true
      try {
        await Promise.all([
          loadProviders(),
          loadCurrentProvider(),
          loadSystemInfo()
        ])
      } catch (error) {
        ElMessage.error('加载数据失败: ' + error.message)
      } finally {
        loading.value = false
      }
    }

    const loadProviders = async () => {
      try {
        providers.value = await configManager.loadProviders()
      } catch (error) {
        console.error('加载供应商失败:', error)
        providers.value = []
      }
    }

    const loadCurrentProvider = async () => {
      try {
        const result = await configManager.getCurrentProviderInfo()
        if (result.success) {
          currentProvider.value = result.data
        } else if (result.message) {
          currentProvider.value = null
        } else {
          throw new Error(result.error)
        }
      } catch (error) {
        console.error('加载当前供应商失败:', error)
        currentProvider.value = null
      }
    }

    const loadSystemInfo = () => {
      const result = configManager.getSystemInfo()
      if (result.success) {
        systemInfo.value = result.data
      } else {
        throw new Error(result.error)
      }
    }

    const showAddDialog = () => {
      editMode.value = false
      Object.assign(form, {
        name: '',
        base_url: 'https://api.anthropic.com',
        auth_token: '',
        api_key: ''
      })
      dialogVisible.value = true
    }

    const showBatchAddDialog = () => {
      batchAddDialogVisible.value = true
      batchAddText.value = ''
      parsedProviders.value = []
    }

    const parseBatchAddText = () => {
      const text = batchAddText.value.trim()
      if (!text) {
        ElMessage.warning('请输入供应商信息')
        return
      }

      const providers = parseSmartFormat(text)

      parsedProviders.value = providers

      if (providers.length === 0) {
        ElMessage.warning('未解析到有效的供应商信息，请检查格式')
      } else {
        ElMessage.success(`成功解析 ${providers.length} 个供应商`)
      }
    }

    // 智能解析格式 - 从每行中提取需要的信息
    const parseSmartFormat = (text) => {
      const providers = []
      const lines = text.split('\n').map(line => line.trim()).filter(line => line)

      let currentProvider = null

      for (const line of lines) {
        // 提取BASE_URL
        const baseUrlMatch = extractBaseUrl(line)
        if (baseUrlMatch) {
          if (!currentProvider) {
            currentProvider = createNewProvider()
          }
          currentProvider.base_url = baseUrlMatch
          continue
        }

        // 提取API_KEY
        const apiKeyMatch = extractApiKey(line)
        if (apiKeyMatch) {
          if (!currentProvider) {
            currentProvider = createNewProvider()
          }
          currentProvider.api_key = apiKeyMatch
          continue
        }

        // 提取AUTH_TOKEN
        const authTokenMatch = extractAuthToken(line)
        if (authTokenMatch) {
          if (!currentProvider) {
            currentProvider = createNewProvider()
          }
          currentProvider.auth_token = authTokenMatch
          continue
        }

        // 如果都不匹配，可能是供应商名称
        const nameMatch = extractProviderName(line)
        if (nameMatch) {
          // 保存之前的provider
          if (currentProvider && isValidProvider(currentProvider)) {
            providers.push(currentProvider)
          }

          // 开始新的provider
          currentProvider = createNewProvider()
          currentProvider.name = nameMatch
        }
      }

      // 保存最后一个provider
      if (currentProvider && isValidProvider(currentProvider)) {
        providers.push(currentProvider)
      }

      return providers
    }

    // 创建新的provider对象
    const createNewProvider = () => ({
      name: '',
      base_url: '',
      auth_token: '',
      api_key: ''
    })

    // 验证provider是否有效
    const isValidProvider = (provider) => {
      return provider.name && provider.base_url && (provider.api_key || provider.auth_token)
    }

    // 提取BASE_URL
    const extractBaseUrl = (line) => {
      // 匹配各种格式的URL
      const patterns = [
        /ANTHROPIC_BASE_URL[=:]\s*([^\s]+)/i,
        /BASE_URL[=:]\s*([^\s]+)/i,
        /(https?:\/\/[^\s]+)/i
      ]

      for (const pattern of patterns) {
        const match = line.match(pattern)
        if (match) {
          return match[1].trim()
        }
      }
      return null
    }

    // 提取API_KEY
    const extractApiKey = (line) => {
      const patterns = [
        /ANTHROPIC_API_KEY[=:]\s*(sk-[^\s]+)/i,
        /API_KEY[=:]\s*(sk-[^\s]+)/i,
        /(?:^|\s)(sk-ant-api03-[^\s]+)/i
      ]

      for (const pattern of patterns) {
        const match = line.match(pattern)
        if (match) {
          return match[1].trim()
        }
      }
      return null
    }

    // 提取AUTH_TOKEN
    const extractAuthToken = (line) => {
      const patterns = [
        /ANTHROPIC_AUTH_TOKEN[=:]\s*(sk-[^\s]+)/i,
        /AUTH_TOKEN[=:]\s*(sk-[^\s]+)/i,
        /(?:^|\s)(sk-acw-[^\s]+)/i,
        /(?:^|\s)(sk-[A-Za-z0-9_-]+)/i
      ]

      for (const pattern of patterns) {
        const match = line.match(pattern)
        if (match) {
          const token = match[1].trim()
          // 排除已经被识别为API_KEY的token
          if (!token.startsWith('sk-ant-api03-')) {
            return token
          }
        }
      }
      return null
    }

    // 提取供应商名称
    const extractProviderName = (line) => {
      // 如果行中包含URL或token，不当作名称
      if (line.includes('http') || line.includes('sk-') || line.includes('export')) {
        return null
      }

      // 清理名称：移除冒号、空格等
      const name = line.replace(/[：:]\s*$/, '').trim()

      // 如果名称太短或包含特殊字符，可能不是有效名称
      if (name.length < 2 || /[=\[\]{}()]/.test(name)) {
        return null
      }

      return name
    }



    const submitBatchAdd = async () => {
      if (parsedProviders.value.length === 0) {
        ElMessage.warning('请先解析供应商信息')
        return
      }

      batchSubmitting.value = true
      let successCount = 0
      let failCount = 0
      const errors = []

      try {
        for (const provider of parsedProviders.value) {
          try {
            const result = await configManager.addProvider(
              provider.name,
              provider.base_url,
              provider.auth_token,
              provider.api_key
            )

            if (result.success) {
              successCount++
            } else {
              failCount++
              errors.push(`${provider.name}: ${result.message}`)
            }
          } catch (error) {
            failCount++
            errors.push(`${provider.name}: ${error.message}`)
          }
        }

        // 显示结果
        if (successCount > 0) {
          ElMessage.success(`成功添加 ${successCount} 个供应商`)
        }

        if (failCount > 0) {
          ElMessage.error(`${failCount} 个供应商添加失败`)
          console.error('批量添加错误:', errors)
        }

        if (successCount > 0) {
          batchAddDialogVisible.value = false
          await refreshData()
        }

      } catch (error) {
        ElMessage.error('批量添加失败: ' + error.message)
      } finally {
        batchSubmitting.value = false
      }
    }

    const editProvider = (provider) => {
      editMode.value = true

      // 直接使用后端返回的完整数据结构
      Object.assign(form, {
        name: provider.name || '',
        base_url: provider.base_url || '',
        auth_token: provider.auth_token || '',
        api_key: provider.api_key || ''
      })
      dialogVisible.value = true
    }

    const submitForm = async () => {
      if (!form.name || !form.base_url) {
        ElMessage.error('请填写名称和BASE_URL')
        return
      }

      if (!form.api_key && !form.auth_token) {
        ElMessage.error('请至少填写API_KEY或AUTH_TOKEN中的一项')
        return
      }

      submitting.value = true
      try {
        let result
        if (editMode.value) {
          result = await configManager.updateProvider(form.name, form.base_url, form.auth_token, form.api_key)
        } else {
          result = await configManager.addProvider(form.name, form.base_url, form.auth_token, form.api_key)
        }

        if (result.success) {
          ElMessage.success(result.message)
          dialogVisible.value = false
          await refreshData()
        } else {
          ElMessage.error(result.message)
        }
      } catch (error) {
        ElMessage.error('操作失败: ' + error.message)
      } finally {
        submitting.value = false
      }
    }

    const switchProvider = async (name) => {
      switching.value = name
      try {
        const result = await configManager.switchProvider(name)
        if (result.success) {
          ElMessage.success(result.message)
          
          // 显示配置脚本对话框
          configScriptDialogVisible.value = true
          configScriptContent.value = `供应商已成功切换到: ${name}`
          
          await refreshData()
        } else {
          ElMessage.error(result.message)
        }
      } catch (error) {
        ElMessage.error('切换失败: ' + error.message)
      } finally {
        switching.value = null
      }
    }

    const deleteProvider = async (name) => {
      try {
        await ElMessageBox.confirm(
          `确定要删除代理商 "${name}" 吗？如果这是当前使用的代理商，当前设置也会被清除。`,
          '确认删除',
          {
            confirmButtonText: '确定删除',
            cancelButtonText: '取消',
            type: 'warning'
          }
        )

        const result = await configManager.removeProvider(name)
        if (result.success) {
          ElMessage.success(result.message)
          await refreshData()
        } else {
          ElMessage.error(result.message)
        }
      } catch (error) {
        if (error !== 'cancel') {
          ElMessage.error('删除失败: ' + error.message)
        }
      }
    }

    const exportConfig = async () => {
      try {
        const config = await configManager.exportConfig()
        const blob = new Blob([JSON.stringify(config, null, 2)], { type: 'application/json' })
        const url = URL.createObjectURL(blob)
        const a = document.createElement('a')
        a.href = url
        a.download = `claude-proxy-config-${new Date().toISOString().split('T')[0]}.json`
        document.body.appendChild(a)
        a.click()
        document.body.removeChild(a)
        URL.revokeObjectURL(url)
        ElMessage.success('配置已导出')
      } catch (error) {
        ElMessage.error('导出配置失败: ' + error.message)
      }
    }

    const showImportDialog = () => {
      fileList.value = []
      importDialogVisible.value = true
    }

    const handleFileChange = (file) => {
      fileList.value = [file]
    }

    const importConfig = async () => {
      if (fileList.value.length === 0) {
        ElMessage.warning('请选择配置文件')
        return
      }

      importing.value = true
      try {
        const file = fileList.value[0].raw
        const text = await file.text()
        const config = JSON.parse(text)

        const result = configManager.importConfig(config)
        if (result.success) {
          ElMessage.success(result.message)
          importDialogVisible.value = false
          await refreshData()
        } else {
          ElMessage.error(result.message)
        }
      } catch (error) {
        ElMessage.error('导入失败: ' + error.message)
      } finally {
        importing.value = false
      }
    }

    // =============================================================================
    // 健康检查方法
    // =============================================================================

    // 检查单个供应商健康状态
    const checkProviderHealth = async (name) => {
      if (!name) return

      healthChecking.value = name
      try {
        const result = await configManager.checkProviderHealth(name)
        if (result.success) {
          providerHealthStatus.value[name] = result.data
          ElMessage.success(`供应商 ${name} 健康检查完成`)

          // 如果是当前供应商，更新当前供应商健康状态
          if (currentProvider.value && currentProvider.value.name === name) {
            currentProviderHealth.value = result.data
          }
        } else {
          ElMessage.error(`健康检查失败: ${result.message}`)
        }
      } catch (error) {
        ElMessage.error(`健康检查失败: ${error.message}`)
      } finally {
        healthChecking.value = null
      }
    }

    // 检查当前供应商健康状态
    const checkCurrentProviderHealth = async () => {
      if (!currentProvider.value) {
        ElMessage.warning('当前未设置任何供应商')
        return
      }

      await checkProviderHealth(currentProvider.value.name)
    }

    // 检查所有供应商健康状态
    const checkAllProvidersHealth = async () => {
      if (providers.value.length === 0) {
        ElMessage.warning('暂无供应商配置')
        return
      }

      // 显示对话框并开始检查
      healthDialogVisible.value = true
      healthDialogLoading.value = true
      healthDialogResults.value = []
      healthDialogSummary.value = null

      try {
        const result = await configManager.checkAllProvidersHealth()
        if (result.success) {
          const { results, summary } = result.data

          // 更新对话框数据
          healthDialogResults.value = results
          healthDialogSummary.value = summary

          // 更新所有供应商的健康状态
          results.forEach(healthData => {
            providerHealthStatus.value[healthData.name] = healthData
          })

          // 更新当前供应商健康状态
          if (currentProvider.value) {
            const currentHealth = results.find(r => r.name === currentProvider.value.name)
            if (currentHealth) {
              currentProviderHealth.value = currentHealth
            }
          }

          ElMessage.success('健康检查完成！')
        } else {
          ElMessage.error(`批量健康检查失败: ${result.message}`)
        }
      } catch (error) {
        ElMessage.error(`批量健康检查失败: ${error.message}`)
      } finally {
        healthDialogLoading.value = false
      }
    }

    // 格式化响应时间
    const formatResponseTime = (ms) => {
      return configManager.formatResponseTime(ms)
    }

    // 刷新健康检查对话框
    const refreshHealthDialog = async () => {
      if (healthDialogVisible.value) {
        await checkAllProvidersHealth()
      }
    }

    const clearHealthCache = () => {
      configManager.clearHealthCache()
      // 清除当前显示的健康状态
      providerHealthStatus.value = {}
      currentProviderHealth.value = null
      ElMessage.success('健康检查缓存已清除')
    }

    // =============================================================================
    // 一键删除方法
    // =============================================================================

    // 显示删除所有供应商的确认对话框
    const showDeleteAllConfirm = () => {
      if (providers.value.length === 0) {
        ElMessage.warning('暂无供应商配置')
        return
      }

      ElMessageBox.confirm(
        `确定要删除所有 ${providers.value.length} 个供应商吗？此操作不可恢复！`,
        '危险操作',
        {
          confirmButtonText: '确定删除',
          cancelButtonText: '取消',
          type: 'warning',
          confirmButtonClass: 'el-button--danger'
        }
      ).then(() => {
        deleteAllProviders()
      }).catch(() => {
        // 用户取消
      })
    }

    // 执行删除所有供应商
    const deleteAllProviders = async () => {
      deletingAll.value = true
      try {
        const result = await configManager.deleteAllProviders()
        if (result.success) {
          ElMessage.success('成功删除所有供应商')
          await refreshData()
          // 清空健康状态缓存
          providerHealthStatus.value = {}
          currentProviderHealth.value = null
        } else {
          ElMessage.error(`删除失败: ${result.message}`)
        }
      } catch (error) {
        ElMessage.error(`删除失败: ${error.message}`)
      } finally {
        deletingAll.value = false
      }
    }

    // 生命周期
    onMounted(() => {
      refreshData()
    })

    return {
      providers,
      currentProvider,
      systemInfo,
      loading,
      switching,
      submitting,
      importing,
      dialogVisible,
      importDialogVisible,
      editMode,
      lastConfigScript,
      fileList,
      form,
      // 配置脚本对话框相关
      configScriptDialogVisible,
      configScriptContent,
      // 批量添加相关
      batchAddDialogVisible,
      batchAddText,
      parsedProviders,
      batchSubmitting,
      // 健康检查相关
      healthChecking,
      healthCheckingAll,
      providerHealthStatus,
      currentProviderHealth,
      healthDialogVisible,
      healthDialogResults,
      healthDialogSummary,
      healthDialogLoading,
      // 一键删除相关
      deletingAll,
      // 方法
      refreshData,
      showAddDialog,
      showBatchAddDialog,
      parseBatchAddText,
      parseSmartFormat,
      submitBatchAdd,
      editProvider,
      submitForm,
      switchProvider,
      deleteProvider,
      exportConfig,
      showImportDialog,
      handleFileChange,
      importConfig,
      // 健康检查方法
      checkProviderHealth,
      checkCurrentProviderHealth,
      checkAllProvidersHealth,
      formatResponseTime,
      refreshHealthDialog,
      clearHealthCache,
      // 一键删除方法
      showDeleteAllConfirm,
      deleteAllProviders
    }
  }
}
</script>

<style>
.config-script-dialog .el-dialog__header {
  padding: 24px 24px 16px 24px;
  border-bottom: 1px solid #f0f0f0;
}

.config-script-dialog .el-dialog__body {
  padding: 24px;
}

.config-script-dialog .el-dialog__footer {
  padding: 16px 24px 24px 24px;
  border-top: 1px solid #f0f0f0;
}

.config-script-dialog .el-dialog {
  border-radius: 16px;
  overflow: hidden;
}
</style>

<style scoped>


.provider-card {
  margin-bottom: 16px;
}

.provider-item {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  padding: 16px;
}

.provider-info {
  flex: 1;
}

.provider-info h4 {
  margin: 0 0 8px 0;
  color: #303133;
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
}

.provider-info p {
  margin: 4px 0;
  color: #606266;
  font-size: 14px;
}

.provider-actions {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
  margin-left: 16px;
}

.provider-actions .el-button {
  margin: 0;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .provider-item {
    flex-direction: column;
    gap: 12px;
  }

  .provider-actions {
    margin-left: 0;
    justify-content: flex-start;
  }


}
</style>
