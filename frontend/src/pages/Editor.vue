<script setup>
import {reactive,ref,onMounted} from 'vue'
import {useRoute,useRouter} from 'vue-router'
import {ElMessage} from 'element-plus'
import {http} from '../api'
const route=useRoute(),router=useRouter(),id=route.params.id,types=ref([]),busy=ref(false)
const f=reactive({title:'',typeId:null,summary:'',content:'',location:'',startTime:'',endTime:'',signupDeadline:'',capacity:30,liveUrl:''})
onMounted(async()=>{types.value=await http.get('/public/types');if(id)Object.assign(f,(await http.get('/admin/activities/'+id)).activity)})
async function save(){busy.value=true;try{const row=await http[id?'put':'post']('/admin/activities'+(id?'/'+id:''),f);ElMessage.success('已保存');router.push('/admin/activities/'+row.id)}catch{}finally{busy.value=false}}
</script><template><header class="heading"><div><router-link to="/admin/activities">← 活动列表</router-link><h1>{{id?'编辑活动':'创建活动'}}</h1></div></header>
<form class="panel editor" @submit.prevent="save"><h2>活动资料</h2><label>活动名称<el-input v-model="f.title" required maxlength="100"/></label><div class="pair"><label>活动类型<el-select v-model="f.typeId" placeholder="选择类型"><el-option v-for="t in types" :key="t.id" :value="t.id" :label="t.name"/></el-select></label><label>报名人数上限<el-input-number v-model="f.capacity" :min="1"/></label></div>
<label>活动简介<el-input v-model="f.summary" type="textarea" required maxlength="500" show-word-limit/></label><label>活动详情<el-input v-model="f.content" type="textarea" :rows="4" maxlength="14000"/></label><label>活动地点<el-input v-model="f.location" required maxlength="200"/></label>
<div class="dates"><label v-for="[key,name] in [['signupDeadline','报名截止'],['startTime','活动开始'],['endTime','活动结束']]" :key="key">{{name}}（北京时间）<el-date-picker v-model="f[key]" type="datetime" value-format="YYYY-MM-DDTHH:mm:ss"/></label></div>
<label>直播链接（选填）<el-input v-model="f.liveUrl" placeholder="https://" maxlength="500"/></label><p>保存后可在活动详情中添加多个附件。</p><el-button native-type="submit" type="primary" :loading="busy">保存活动</el-button></form></template>
