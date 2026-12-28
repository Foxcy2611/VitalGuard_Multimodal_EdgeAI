// Vai trò giao diện demo. Máy chủ phải xác thực độc lập khi bật kênh quản trị thật.
export const AUTH_KEY='vitalguard-demo-session-v1';
const DEMO_USERNAME='admin';
const DEMO_PASSWORD='vitalguard2026';

function read(storage,source){
  try{
    const value=JSON.parse(storage.getItem(AUTH_KEY));
    if(value?.role==='admin')return {role:'admin',source};
  }catch{}
  return null;
}
export function getSession(){
  return read(sessionStorage,'session')||read(localStorage,'local')||{role:'viewer',source:'public'};
}
export function loginAdmin(username,password,remember){
  if(username.trim()!==DEMO_USERNAME||password!==DEMO_PASSWORD)return null;
  logout();
  const storage=remember?localStorage:sessionStorage;
  try{storage.setItem(AUTH_KEY,JSON.stringify({role:'admin'}));return {role:'admin',source:remember?'local':'session'};}
  catch{return null;}
}
export function enterViewer(){
  logout();
  return {role:'viewer',source:'public'};
}
export function logout(){
  try{localStorage.removeItem(AUTH_KEY);}catch{}
  try{sessionStorage.removeItem(AUTH_KEY);}catch{}
}
