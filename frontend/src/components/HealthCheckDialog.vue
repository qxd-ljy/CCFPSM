<template>
  <el-dialog
    v-model="visible"
    title="健康检查结果"
    width="600px"
    @close="handleClose">
    
    <div v-if="loading" style="text-align: center; padding: 40px;">
      <el-icon class="is-loading" style="font-size: 32px; color: #409eff;">
        <Loading />
      </el-icon>
      <p style="margin-top: 16px; color: #666;">正在检查供应商健康状态...</p>
    </div>
    
    <div v-else-if="results.length > 0">
      <!-- 汇总信息 -->
      <div v-if="summary" style="margin-bottom: 20px;">
        <el-card shadow="never">
          <div style="display: flex; justify-content: space-around; text-align: center;">
            <div>
              <div style="font-size: 24px; font-weight: bold; color: #303133;">{{ summary.total }}</div>
              <div style="color: #909399; font-size: 14px;">总计</div>
            </div>
            <div>
              <div style="font-size: 24px; font-weight: bold; color: #67c23a;">{{ summary.healthy }}</div>
              <div style="color: #909399; font-size: 14px;">健康</div>
            </div>
            <div>
              <div style="font-size: 24px; font-weight: bold; color: #f56c6c;">{{ summary.unhealthy }}</div>
              <div style="color: #909399; font-size: 14px;">不健康</div>
            </div>
          </div>
        </el-card>
      </div>
      
      <!-- 详细结果 -->
      <div class="health-results">
        <div 
          v-for="result in results" 
          :key="result.name"
          class="health-item">
          <el-card shadow="hover" style="margin-bottom: 12px;">
            <div class="health-item-header">
              <div class="health-item-title">
                <h4 style="margin: 0; display: flex; align-items: center;">
                  <el-icon 
                    :style="{ 
                      color: result.status === 'healthy' ? '#67c23a' : '#f56c6c',
                      marginRight: '8px',
                      fontSize: '18px'
                    }">
                    <CircleCheck v-if="result.status === 'healthy'" />
                    <CircleClose v-else />
                  </el-icon>
                  {{ result.name }}
                  <el-tag 
                    :type="result.status === 'healthy' ? 'success' : 'danger'"
                    size="small"
                    style="margin-left: 12px;">
                    {{ result.status === 'healthy' ? '✓ 健康' : '✗ 不健康' }}
                  </el-tag>
                  <el-tag 
                    v-if="result.cached"
                    type="info"
                    size="small"
                    style="margin-left: 8px;">
                    缓存
                  </el-tag>
                </h4>
              </div>
            </div>
            
            <div class="health-item-details">
              <div class="detail-row">
                <span class="detail-label">URL:</span>
                <span class="detail-value">{{ result.url }}</span>
              </div>
              <div class="detail-row">
                <span class="detail-label">响应时间:</span>
                <span class="detail-value">{{ formatResponseTime(result.responseTime) }}</span>
              </div>
              <div class="detail-row">
                <span class="detail-label">详细信息:</span>
                <span class="detail-value">{{ result.details }}</span>
              </div>
              <div v-if="result.cached && result.age" class="detail-row">
                <span class="detail-label">缓存时间:</span>
                <span class="detail-value">{{ result.age }}秒前</span>
              </div>
            </div>
          </el-card>
        </div>
      </div>
    </div>
    
    <div v-else style="text-align: center; padding: 40px;">
      <el-empty description="暂无健康检查结果" />
    </div>
    
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="handleClose">关闭</el-button>
        <el-button 
          type="primary" 
          @click="refreshResults"
          :loading="loading">
          刷新
        </el-button>
      </span>
    </template>
  </el-dialog>
</template>

<script>
import { ref, watch } from 'vue'
import { Loading, CircleCheck, CircleClose } from '@element-plus/icons-vue'

export default {
  name: 'HealthCheckDialog',
  components: {
    Loading,
    CircleCheck,
    CircleClose
  },
  props: {
    modelValue: {
      type: Boolean,
      default: false
    },
    results: {
      type: Array,
      default: () => []
    },
    summary: {
      type: Object,
      default: null
    },
    loading: {
      type: Boolean,
      default: false
    }
  },
  emits: ['update:modelValue', 'refresh'],
  setup(props, { emit }) {
    const visible = ref(props.modelValue)
    
    // 监听外部传入的 modelValue 变化
    watch(() => props.modelValue, (newVal) => {
      visible.value = newVal
    })
    
    // 监听内部 visible 变化
    watch(visible, (newVal) => {
      emit('update:modelValue', newVal)
    })
    
    const handleClose = () => {
      visible.value = false
    }
    
    const refreshResults = () => {
      emit('refresh')
    }
    
    const formatResponseTime = (ms) => {
      if (ms < 1000) {
        return `${ms}ms`
      } else {
        return `${(ms / 1000).toFixed(2)}s`
      }
    }
    
    return {
      visible,
      handleClose,
      refreshResults,
      formatResponseTime
    }
  }
}
</script>

<style scoped>
.health-results {
  max-height: 400px;
  overflow-y: auto;
}

.health-item-header {
  margin-bottom: 12px;
}

.health-item-details {
  font-size: 14px;
}

.detail-row {
  display: flex;
  margin-bottom: 6px;
  align-items: flex-start;
}

.detail-label {
  min-width: 80px;
  color: #909399;
  font-weight: 500;
}

.detail-value {
  flex: 1;
  color: #303133;
  word-break: break-all;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

/* 自定义滚动条 */
.health-results::-webkit-scrollbar {
  width: 6px;
}

.health-results::-webkit-scrollbar-track {
  background: #f1f1f1;
  border-radius: 3px;
}

.health-results::-webkit-scrollbar-thumb {
  background: #c1c1c1;
  border-radius: 3px;
}

.health-results::-webkit-scrollbar-thumb:hover {
  background: #a8a8a8;
}
</style>
