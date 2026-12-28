<script setup>
import {ref,onMounted,onBeforeUnmount} from 'vue'
import {useRoute} from 'vue-router'
import {http,dt} from '../api'
const id=useRoute().params.id,base='/admin/activities/'+id,a=ref({}),stats=ref({}),rows=ref([]),qr=ref(''),left=ref(0),error=ref('')
let deadline=0,retryAt=0,timer,rosterTimer,loading=false,active=true
async function refresh(){
  if(loading || !active)return
  loading=true
  try{const begin=performance.now(),data=await http.get(base+'/checkin/qrcode',{quiet:true})
    if(!active)return
    deadline=begin+data.expiresAt-data.serverTime;qr.value=data.image;error.value='';left.value=Math.max(0,Math.ceil((deadline-performance.now())/1000))
  }catch(e){error.value=e.message;qr.value='';retryAt=performance.now()+3000}finally{loading=false}
}
async function roster(){[stats.value,rows.value]=await Promise.all([http.get(base+'/statistics'),http.get(base+'/registrations')])}
onMounted(async()=>{a.value=(await http.get(base)).activity;if(!active)return;await Promise.all([refresh(),roster()]);if(!active)return
  timer=setInterval(()=>{left.value=Math.max(0,Math.ceil((deadline-performance.now())/1000));if(left.value===0 && performance.now()>=retryAt){qr.value='';refresh()}},200)
  rosterTimer=setInterval(roster,5000)
})
onBeforeUnmount(()=>{active=false;clearInterval(timer);clearInterval(rosterTimer)})
</script><template><header class="heading"><div><router-link :to="base">← 活动详情</router-link><h1>现场签到</h1></div></header><div class="board"><section class="projector"><span class="category">动态签到码</span><h2>{{a.title}}</h2><img v-if="qr && left>0" :src="qr" alt="现场动态签到二维码"><p v-if="error">{{error}}</p><b v-else>{{left}} 秒后更新</b></section><section class="panel"><h2>签到进度</h2><strong class="stat">{{stats.checked ?? 0}} <small>/ {{stats.registered ?? 0}} 人</small></strong><el-progress :percentage="stats.rate || 0" color="#21745e"/><div class="sectionhead"><h3>现场名单</h3><el-button link @click="roster">刷新</el-button></div><div class="roster" v-for="r in rows" :key="r.phone"><span>{{r.name}}</span><small>{{r.checked?dt(r.checkinAt):'待签到'}}</small></div></section></div></template>
