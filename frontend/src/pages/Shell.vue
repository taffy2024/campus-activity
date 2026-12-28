<script setup>
import {useRouter} from 'vue-router'
import {http} from '../api'
const router=useRouter()
async function logout(){await http.post('/admin/auth/logout');router.push('/login')}
</script><template><div class="shell"><aside>
<div class="brand"><b class="mark">学</b><strong>学生活动中心<small>校园事务管理</small></strong></div>
<nav><router-link to="/admin" exact-active-class="current">工作台</router-link><router-link to="/admin/activities" active-class="current">活动列表</router-link><router-link to="/admin/new" active-class="current">创建活动</router-link></nav>
<button class="exit" @click="logout">退出管理端 ↗</button></aside><main class="workspace"><router-view :key="$route.fullPath"/></main></div></template>
