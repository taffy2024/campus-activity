<script setup>
import {ref} from 'vue'
import {useRouter} from 'vue-router'
import {http} from '../api'
const router=useRouter(),username=ref(''),password=ref(''),busy=ref(false)
async function login(){busy.value=true;try{await http.post('/admin/auth/login',new URLSearchParams({username:username.value,password:password.value}));router.replace('/admin')}catch{}finally{busy.value=false}}
</script><template><main class="login"><section class="loginIntro"><b class="mark big">学</b><p>校园事务管理</p><h1>学生活动中心</h1><div class="rule"></div><p>发布活动、管理报名与现场签到</p></section><form class="loginForm" @submit.prevent="login"><h2>管理员登录</h2><label>管理员账号<el-input v-model="username" autocomplete="username" required/></label><label>登录密码<el-input v-model="password" type="password" show-password autocomplete="current-password" required/></label><el-button native-type="submit" type="primary" :loading="busy">进入工作台</el-button></form></main></template>
