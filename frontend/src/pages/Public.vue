<script setup>
import {ref,reactive,onMounted,onBeforeUnmount} from 'vue'
import {useRoute} from 'vue-router'
import {http} from '../api'
import Poster from '../components/Poster.vue'
const props=defineProps({mode:String}),route=useRoute(),no=route.params.no,base='/public/activities/'+no
const a=ref(),colleges=ref([]),fatal=ref(''),message=ref(''),success=ref(false),busy=ref(false),seconds=ref(0)
const form=reactive({name:'',phone:'',collegeId:null})
let timer,active=true
onMounted(async()=>{try{
  if(props.mode==='checkin'){
    const begin=performance.now(),data=await http.get(base+'/checkin',{params:{token:route.query.token || ''},quiet:true})
    if(!active)return
    a.value=data;const end=begin+data.expiresAt-data.serverTime
    const tick=()=>{seconds.value=Math.max(0,Math.ceil((end-performance.now())/1000));if(!seconds.value&&!success.value)fatal.value='二维码已过期，请重新扫描现场二维码。'}
    tick();timer=setInterval(tick,200)
  }else{a.value=await http.get(base,{quiet:true});if(props.mode==='signup')colleges.value=await http.get('/public/colleges')}
}catch(e){fatal.value=e.message}})
onBeforeUnmount(()=>{active=false;clearInterval(timer)})
async function submit(){busy.value=true;message.value='';try{
  await http.post(base+(props.mode==='checkin'?'/checkin':'/register'),props.mode==='checkin'?{phone:form.phone,token:route.query.token}:form,{quiet:true})
  success.value=true;clearInterval(timer)
}catch(e){message.value=e.message}finally{busy.value=false}}
</script><template><main class="public"><div class="publicBrand"><b class="mark">学</b> 学生活动中心</div>
<section v-if="success" class="panel result"><h1>{{mode==='checkin'?'签到成功':'报名成功'}}</h1><p>{{a.title}}</p><p>{{mode==='checkin'?'本次到场已记录。':'请在现场使用报名时的手机号扫码签到。'}}</p></section>
<section v-else-if="fatal" class="panel result"><h1>{{mode==='checkin'?'签到暂不可用':'活动入口已失效'}}</h1><p>{{fatal}}</p></section>
<template v-else-if="a"><Poster v-if="mode==='act'" :a="a" :attachments="a.attachments"/><form v-else class="panel mobileform" @submit.prevent="submit"><span class="eyebrow">{{mode==='checkin'?'现场签到':'匿名报名'}}</span><h1>{{a.title}}</h1><p v-if="mode==='checkin'" aria-live="polite">二维码剩余 {{seconds}} 秒{{seconds<=8?'，请尽快提交':''}}</p><template v-if="mode==='signup'"><p>剩余 {{a.capacity-a.registeredCount}} 席</p><label>姓名<el-input v-model="form.name" maxlength="50" required autocomplete="name"/></label><label>学院<el-select v-model="form.collegeId" placeholder="请选择学院"><el-option v-for="c in colleges" :key="c.id" :label="c.name" :value="c.id"/></el-select></label></template><label>{{mode==='checkin'?'报名时使用的手机号':'手机号'}}<el-input v-model="form.phone" type="tel" maxlength="11" required autocomplete="tel"/></label><p v-if="message" role="alert" class="err">{{message}}</p><el-button type="primary" native-type="submit" :loading="busy" :disabled="mode==='signup' && a.capacity<=a.registeredCount">{{mode==='checkin'?'确认签到':a.capacity<=a.registeredCount?'名额已满':'提交报名'}}</el-button></form></template><p v-else>正在读取活动…</p></main></template>
