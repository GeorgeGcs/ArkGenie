const {test} = require('node:test');
const assert = require('node:assert/strict');
const {createLoader} = require('./helpers/ets-loader.cjs');
const {A2uiPlayback,mediaTime}=createLoader()('genui/src/main/ets/model/A2uiPlayback.ets');

test('media policies only see HTTPS inputs and must explicitly allow the matching kind',()=>{
  let calls=0;
  const allow=()=>{ calls++;return true; };
  for(const url of ['','file:///raw','http://a.test/a','https://','https://u:p@a.test/','https://a.test\\b','../video',
    'https://a.test:abc/movie','https://a.test:65536/a','https://:443/x','https://a.test:0/x',
    'https://a.test/line\nbreak','https://a.test/'+'a'.repeat(8192)]) {
    assert.equal(A2uiPlayback.authorize(url,false,allow),false);
  }
  assert.equal(calls,0);
  const url='https://media.example.org/a.m4a';
  assert.equal(A2uiPlayback.authorize(url,false,()=>false),false);
  assert.equal(A2uiPlayback.authorize(url,true,()=>{throw Error('host error')}),false);
  assert.equal(A2uiPlayback.authorize(url,false,allow),true);
  assert.equal(calls,1);
  const audio={audio:'media/lake.m4a'};
  const video={video:{id:1,type:2}};
  assert.equal(A2uiPlayback.authorize(url,true,()=>audio),false);
  assert.equal(A2uiPlayback.authorize(url,false,()=>video),false);
  assert.equal(A2uiPlayback.authorize(url,false,()=>audio),audio);
  assert.equal(A2uiPlayback.authorize(url,true,()=>video),video);
  for (const audio of ['../a.m4a','file:///a','\\bad','/absolute','a/../secret']) {
    assert.equal(A2uiPlayback.authorize(url,false,()=>({audio})),false);
  }
});

test('two overlapping play requests wait for release and obsolete callbacks cannot stop the new owner', async()=>{
  const session = new A2uiPlayback();
  const other = new A2uiPlayback();
  let unlock;
  const closed = new Promise(resolve=>{unlock=resolve});
  const closedIds=[];
  const first = session.claim(async()=>{closedIds.push(1);await closed});
  const independent = other.claim(async()=>{});
  assert.equal(await session.ready(first),true);
  const second = session.claim(async()=>{closedIds.push(2)});
  let result;
  const waiting = session.ready(second).then(v=>{result=v});
  const third = session.claim(async()=>{closedIds.push(3)});
  await new Promise(resolve=>setImmediate(resolve));
  assert.equal(result,undefined);
  assert.deepEqual(closedIds,[1,2]);
  unlock();
  await waiting;
  assert.equal(result,false);
  assert.equal(await session.ready(third),true);
  session.stop(first);
  session.stop(second);
  assert.equal(session.current(third),true);
  session.stop();session.stop();
  assert.deepEqual(closedIds,[1,2,3]);
  assert.equal(session.current(third),false);
  assert.equal(other.current(independent),true);
  other.stop();
});

test('repeated ownership changes and a failed close leave no active owners',async()=>{
  const session=new A2uiPlayback();
  let active=0;
  for(let i=0;i<20;i++){
    const token=session.claim(async()=>{active--;if(i===8)throw new Error('already closed')});
    assert.equal(await session.ready(token),true);
    active++;
    assert.equal(active,1);
    session.stop(token);
  }
  assert.equal(active,0);
  assert.equal(mediaTime(8.5),'00:08');
  assert.equal(mediaTime(3670),'61:10');
  assert.equal(mediaTime(-5),'00:00');
});

function player(){
  const log=[];
  const handlers={};
  return {
    state:'idle',duration:24250,currentTime:0,log,
    on:(name,callback)=>{handlers[name]=callback},
    fire:(event,arg)=>handlers[event](arg),
    async prepare(){log.push('prepare')},async play(){log.push('play')},async pause(){log.push('pause')},
    async release(){log.push('release')},seek(ms,mode){log.push(['seek',ms,mode])}
  };
}
function fixture(create){
  const calls=[];
  const media={createAVPlayer:create,SeekMode:{SEEK_CLOSEST:2}};
  const {AudioTrack}=createLoader({mocks:{'@kit.MediaKit':{media}}})('genui/src/main/ets/AudioTrack.ets');
  return {
    calls,track:new AudioTrack({state:s=>calls.push(s),progress:(t,d)=>calls.push([t,d]),failed:()=>calls.push('error')})
  };
}

test('AVPlayer preparation, time units, delayed events and descriptor cleanup',async t=>{
  globalThis.canIUse=()=>true;
  t.after(()=>delete globalThis.canIUse);
  const p=player();
  const {track,calls}=fixture(async()=>p);
  const opened=[];
  const descriptor={fd:10,offset:100,length:1000};
  const raw='media/lake.m4a';
  await track.start('https://media.example.org/lake',raw,{
    getRawFdSync(name){opened.push('open '+name);return descriptor},
    closeRawFdSync(name){opened.push('close '+name)}
  });
  assert.deepEqual(p.fdSrc,descriptor);
  assert.equal(p.url,undefined);
  p.fire('stateChange','initialized');p.fire('stateChange','prepared');
  p.state='playing';p.fire('stateChange','playing');
  p.fire('timeUpdate',1550);track.toggle();p.state='paused';p.fire('stateChange','paused');
  track.seek(12.5);p.fire('seekDone',12500);track.toggle();
  p.fire('stateChange','completed');
  await track.release();
  Object.defineProperty(p,'currentTime',{get(){throw Error('player already released')}});
  p.fire('durationUpdate');p.fire('seekDone',5000);
  p.fire('stateChange','prepared');p.fire('timeUpdate',2000);p.fire('error',new Error('obsolete'));
  await track.release();
  assert.deepEqual(opened,['open '+raw,'close '+raw]);
  assert.deepEqual(calls,[[0,24.25],'playing',[1.55,24.25],'paused',[12.5,24.25],'completed']);
  assert.deepEqual(p.log,['prepare','play','pause',['seek',12500,2],'play','release']);
});

test('stopping while AVPlayer creation is pending does not set a source or leak a player',async t=>{
  globalThis.canIUse=()=>true;
  t.after(()=>delete globalThis.canIUse);
  let finish;
  const p=player();
  const {track,calls}=fixture(()=>new Promise(resolve=>{finish=resolve}));
  const start=track.start('https://a.test/a','');
  await track.release();
  finish(p);
  await start;
  assert.deepEqual(p.log,['release']);
  assert.equal(p.url,undefined);
  assert.deepEqual(calls,[]);
});

test('permission or decoder failure is observable and independent new players can retry',async t=>{
  globalThis.canIUse=()=>false;
  t.after(()=>delete globalThis.canIUse);
  const p=player();
  let f=fixture(async()=>p);
  await f.track.start('https://a.test/source','');
  assert.equal(p.url,undefined);
  assert.deepEqual(f.calls,['error']);
  globalThis.canIUse=name=>name.endsWith('.AVPlayer');
  f=fixture(async()=>p);
  await f.track.start('https://a.test/source','');
  assert.deepEqual(f.calls,['error']);
  globalThis.canIUse=()=>true;
  f=fixture(async()=>null);
  await f.track.start('https://a.test/source','');
  assert.deepEqual(f.calls,['error']);
  f=fixture(async()=>p);
  await f.track.start('https://a.test/source','');
  assert.equal(p.url,'https://a.test/source');
  p.fire('error',new Error('decode'));
  assert.deepEqual(f.calls,['error']);
  await f.track.release();
  assert.deepEqual(p.log,['release']);
});
