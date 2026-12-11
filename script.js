const menu=document.querySelector('.menu'),nav=document.querySelector('nav');
menu.addEventListener('click',()=>{const open=nav.classList.toggle('open');menu.setAttribute('aria-expanded',String(open));});
document.querySelectorAll('nav a').forEach(a=>a.addEventListener('click',()=>nav.classList.remove('open')));
document.querySelector('#year').textContent=new Date().getFullYear();

const API_BASE=(window.SITE_CONFIG?.API_BASE_URL||'').replace(/\/+$/,'');
async function apiGet(path){
  if(!API_BASE) return null;
  const response=await fetch(API_BASE+path,{headers:{Accept:'application/json'}});
  if(!response.ok) throw new Error('API request failed');
  return response.json();
}
function addText(parent,tag,className,value){
  const node=document.createElement(tag);
  if(className) node.className=className;
  node.textContent=value??'';
  parent.appendChild(node);
  return node;
}
async function loadMinistryContent(){
  if(!API_BASE) return;
  const sermonFeed=document.querySelector('#sermon-feed');
  const eventFeed=document.querySelector('#event-feed');
  try{
    const [sermons,events]=await Promise.all([
      apiGet('/api/v1/public/sermons?limit=6'),
      apiGet('/api/v1/public/events?limit=6')
    ]);
    sermonFeed.replaceChildren();
    if(sermons?.data?.length){
      sermons.data.forEach(item=>{
        const card=document.createElement('article');
        addText(card,'h3','',item.title);
        if(item.scripture_reference) addText(card,'small','',item.scripture_reference);
        if(item.description) addText(card,'p','',item.description);
        if(item.media_url){
          const link=document.createElement('a'); link.href=item.media_url; link.target='_blank'; link.rel='noopener noreferrer';
          link.textContent='Watch or listen'; card.appendChild(link);
        }
        sermonFeed.appendChild(card);
      });
    }else addText(sermonFeed,'p','','New teachings will be published here soon.');
    eventFeed.replaceChildren();
    if(events?.data?.length){
      addText(eventFeed,'h3','','Upcoming ministry events');
      events.data.forEach(item=>{
        const entry=document.createElement('article');
        addText(entry,'h3','',item.title);
        addText(entry,'p','',new Date(item.starts_at).toLocaleString());
        if(item.location) addText(entry,'p','',item.location);
        if(item.description) addText(entry,'p','',item.description);
        if(item.livestream_url){
          const link=document.createElement('a'); link.href=item.livestream_url; link.target='_blank'; link.rel='noopener noreferrer'; link.textContent='Open livestream'; entry.appendChild(link);
        }
        eventFeed.appendChild(entry);
      });
    }
  }catch(error){
    console.warn('Ministry content is temporarily unavailable.',error);
    addText(sermonFeed,'p','','Teachings are temporarily unavailable. Please visit our YouTube channel.');
  }
}
loadMinistryContent();

document.querySelector('#prayer-form').addEventListener('submit',e=>{
  e.preventDefault();
  const d=new FormData(e.currentTarget);
  const subject=encodeURIComponent('Prayer request from '+d.get('name'));
  const body=encodeURIComponent('Name: '+d.get('name')+'\nEmail: '+d.get('email')+'\n\nPrayer request:\n'+d.get('message'));
  location.href='mailto:throneofgraceministrytv@gmail.com?subject='+subject+'&body='+body;
});