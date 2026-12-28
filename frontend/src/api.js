import axios from 'axios'
import { ElMessage } from 'element-plus'
export const http=axios.create({baseURL:'/api',timeout:15000})
// 每个写请求先取当前会话的 CSRF 令牌，登录与退出后同样适用。
http.interceptors.request.use(async config=>{
  if(!['get','head','options'].includes(config.method)){
    const {data}=await axios.get('/api/csrf')
    config.headers[data.data.header]=data.data.token
  }
  return config
})
http.interceptors.response.use(r=>r.data.data,e=>{
  const msg=e.response?.data?.message || '连接失败，请检查服务器后重试'
  const quiet=e.config?.quiet
  if(!quiet) ElMessage.error(msg)
  if(e.response?.status===401 && location.pathname.startsWith('/admin')) location.assign('/login')
  return Promise.reject(new Error(msg))
})
export const states=['未发布','报名中','已截止','已结束']
export const dt=s=>s?s.replace('T',' ').slice(0,16):'—'
export async function copy(text){
  try {
    if(navigator.clipboard?.writeText) await navigator.clipboard.writeText(text)
    else {const t=document.createElement('textarea');t.value=text;document.body.append(t);t.select();const ok=document.execCommand('copy');t.remove();if(!ok)throw new Error()}
    ElMessage.success('链接已复制')
  } catch {window.prompt('请复制链接',text)}
}
