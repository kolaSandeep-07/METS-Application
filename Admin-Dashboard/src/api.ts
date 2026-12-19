const API_BASE_URL = (import.meta as any).env?.VITE_API_BASE_URL || 'http://127.0.0.1:8000/api/v1'
const TOKEN_KEY = 'mets_admin_access_token'
export type AdminUser = { id:number; full_name:string; email:string; role:string }
export type DashboardSummary = { total_employees:number; total_teams:number; employees_checked_in_today:number; pending_attendance_approvals:number; dashboard_date:string }
export function getAdminSession(){ return window.sessionStorage.getItem(TOKEN_KEY) }
export function saveAdminSession(token:string){ window.sessionStorage.setItem(TOKEN_KEY,token) }
export function clearAdminSession(){ window.sessionStorage.removeItem(TOKEN_KEY) }
async function request<T>(path:string, options:RequestInit = {}):Promise<T>{
 const headers = new Headers(options.headers)
 headers.set('Accept','application/json')
 if(options.body && !headers.has('Content-Type')) headers.set('Content-Type','application/json')
 const token=getAdminSession()
 if(token) headers.set('Authorization',`Bearer ${token}`)
 let response:Response
 try { response=await fetch(`${API_BASE_URL}${path}`,{...options,headers}) }
 catch { throw new Error(`Cannot reach METS API at ${API_BASE_URL}. Check that the backend is running and CORS allows this dashboard origin.`) }
 const raw=await response.text()
 let body:any=null
 try { body=raw?JSON.parse(raw):null } catch { body=raw }
 if(!response.ok){
   if(response.status===401){clearAdminSession()}
   const detail=body && typeof body==='object' ? body.detail : null
   throw new Error(typeof detail==='string'?detail:`API request failed (${response.status})`)
 }
 return body as T
}
async function download(path:string, filename:string):Promise<void>{
 const headers=new Headers({Accept:'text/csv, application/octet-stream'})
 const token=getAdminSession()
 if(token) headers.set('Authorization',`Bearer ${token}`)
 let response:Response
 try { response=await fetch(`${API_BASE_URL}${path}`,{headers}) }
 catch { throw new Error(`Cannot reach METS API at ${API_BASE_URL}.`) }
 if(!response.ok){
   const raw=await response.text()
   let detail:string|undefined
   try { const body=JSON.parse(raw); detail=typeof body?.detail==='string'?body.detail:undefined } catch {}
   if(response.status===401) clearAdminSession()
   throw new Error(detail || `Export failed (${response.status})`)
 }
 const blob=await response.blob()
 const objectUrl=URL.createObjectURL(blob)
 const anchor=document.createElement('a')
 anchor.href=objectUrl
 anchor.download=filename
 document.body.appendChild(anchor)
 anchor.click()
 anchor.remove()
 URL.revokeObjectURL(objectUrl)
}
export const api={
 get:<T>(path:string)=>request<T>(path),
 post:<T=unknown>(path:string,data:unknown)=>request<T>(path,{method:'POST',body:JSON.stringify(data)}),
 patch:<T=unknown>(path:string,data:unknown)=>request<T>(path,{method:'PATCH',body:JSON.stringify(data)}),
 delete:<T=unknown>(path:string)=>request<T>(path,{method:'DELETE'}),
 download,
}
