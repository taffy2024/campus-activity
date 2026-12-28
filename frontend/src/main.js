import {createApp} from 'vue'
import {createRouter,createWebHistory} from 'vue-router'
import ElementPlus from 'element-plus'
import zhCn from 'element-plus/es/locale/lang/zh-cn'
import 'element-plus/dist/index.css'
import './style.css'
import App from './App.vue'
import Login from './pages/Login.vue'
import Shell from './pages/Shell.vue'
import Activities from './pages/Activities.vue'
import Editor from './pages/Editor.vue'
import Detail from './pages/Detail.vue'
import Board from './pages/Board.vue'
import Public from './pages/Public.vue'
import {http} from './api'
const routes=[{path:'/',redirect:'/admin'},{path:'/login',component:Login},
  {path:'/admin',component:Shell,children:[
    {path:'',component:Activities,props:{overview:true}},
    {path:'activities',component:Activities},{path:'new',component:Editor},
    {path:'activities/:id/edit',component:Editor},{path:'activities/:id',component:Detail},
    {path:'activities/:id/board',component:Board}]},
  ...['act','signup','checkin'].map(mode=>({path:'/'+mode+'/:no',component:Public,props:{mode}}))]
const router=createRouter({history:createWebHistory(),routes})
router.beforeEach(async to=>{
  if(to.path.startsWith('/admin')){
    try{await http.get('/admin/auth/me',{quiet:true})}catch{return '/login'}
  }
})
createApp(App).use(router).use(ElementPlus,{locale:zhCn}).mount('#app')
