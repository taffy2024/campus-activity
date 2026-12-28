<script setup>
import {ref,reactive,onMounted,computed} from 'vue'
import {http,states,dt} from '../api'
defineProps({overview:Boolean})
const rows=ref([]),types=ref([]),loading=ref(false),range=ref(null)
const f=reactive({keyword:'',type:null,status:null})
async function load(){loading.value=true;try{rows.value=await http.get('/admin/activities',{params:{...f,from:range.value?.[0],to:range.value?.[1]}})}finally{loading.value=false}}
onMounted(async()=>{types.value=await http.get('/public/types');await load()})
const stats=computed(()=>[rows.value.length,rows.value.filter(a=>a.status===1).length,rows.value.reduce((s,a)=>s+a.registeredCount,0),rows.value.reduce((s,a)=>s+a.checkedIn,0)])
</script><template><header class="heading"><div><p class="eyebrow">学生活动中心</p><h1>{{overview?'活动工作台':'活动列表'}}</h1></div><el-button type="primary" @click="$router.push('/admin/new')">＋ 创建活动</el-button></header>
<section v-if="overview" class="metrics"><div v-for="(v,i) in stats" :key="i"><small>{{['活动总数','开放报名','累计报名人次','累计签到人次'][i]}}</small><b>{{v}}</b></div></section>
<section class="panel"><div class="sectionhead"><h2>{{overview?'近期活动':'全部活动'}}</h2><router-link v-if="overview" to="/admin/activities">查看全部 →</router-link></div>
<form v-if="!overview" class="filters" @submit.prevent="load"><el-input v-model="f.keyword" clearable placeholder="搜索活动名称"/><el-select v-model="f.type" clearable placeholder="全部类型"><el-option v-for="t in types" :key="t.id" :label="t.name" :value="t.id"/></el-select>
<el-select v-model="f.status" clearable placeholder="全部状态"><el-option v-for="(s,i) in states" :key="i" :label="s" :value="i"/></el-select>
<el-date-picker v-model="range" type="datetimerange" value-format="YYYY-MM-DDTHH:mm:ss" start-placeholder="开始时间从" end-placeholder="至"/><el-button native-type="submit" type="primary">查询</el-button></form>
<el-table :data="overview?rows.slice(0,8):rows" v-loading="loading" empty-text="没有符合条件的活动"><el-table-column label="活动" min-width="208"><template #default="{row}"><router-link class="titleLink" :to="'/admin/activities/'+row.id">{{row.title}}</router-link><small>{{row.typeName}} · {{row.location}}</small></template></el-table-column>
<el-table-column label="状态" width="90"><template #default="{row}"><span :class="'state s'+row.status">{{states[row.status]}}</span></template></el-table-column><el-table-column label="开始时间" min-width="144"><template #default="{row}">{{dt(row.startTime)}}</template></el-table-column>
<el-table-column v-if="!overview" label="首次发布" min-width="150"><template #default="{row}">{{dt(row.publishedAt)}}</template></el-table-column><el-table-column label="报名 / 上限" width="100"><template #default="{row}">{{row.registeredCount}} / {{row.capacity}}</template></el-table-column><el-table-column label="剩余" width="62"><template #default="{row}">{{row.capacity-row.registeredCount}}</template></el-table-column><el-table-column prop="checkedIn" label="签到" width="62"/></el-table></section></template>
