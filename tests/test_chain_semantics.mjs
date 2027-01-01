// Usage: node tests/test_chain_semantics.mjs APPLIED_SOURCE_DIRECTORY
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import crypto from 'node:crypto';
const root=path.resolve(import.meta.dirname,'..');
const manifest=JSON.parse(fs.readFileSync(path.join(root,'patch-chain-manifest.json')));
assert.equal(manifest.entries.length,19);
for(const entry of manifest.entries){
  assert.match(entry.source_commit,/^[a-f0-9]{40}$/);
  assert.match(entry.base_commit,/^[a-f0-9]{40}$/);
  assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(root,entry.patch))).digest('hex'),entry.sha256,entry.id);
}
const source=path.resolve(process.argv[2]);
const read=file=>fs.readFileSync(path.join(source,file),'utf8');
for(const [file,expected] of Object.entries(manifest.exact_final_files)){
  assert.equal(crypto.createHash('sha256').update(read(file)).digest('hex'),expected.sha256,`final source hash: ${file}`);
}
const fileList=id=>manifest.entries.find(e=>e.id===id).files.map(f=>f.path);
assert.equal(fileList('2322').length,10);
assert.deepEqual(fileList('fork#8').sort(),['web/app/runs.js','web/artifacts.css','webtest/tests/runs-actions.test.mjs'].sort());
function extract(file,name){
  const text=read(file),start=text.search(new RegExp(`^(?:async )?function ${name}\\(`,'m'));
  assert.ok(start>=0,name);
  const tail=text.slice(start),end=tail.slice(1).search(/\n(?:async )?function /);
  return end<0?tail:tail.slice(0,end+1);
}
const state={data:{runs:[],tasks:[]}};
const ctx=vm.createContext({state});
vm.runInContext(extract('web/app/issue-model.js','issueIdForRun'),ctx);
const run=(id,parentRunId,issueId)=>({id,executionContext:{parentRunId,issueId}});
function check(runs,tasks,active,id,expected){
  state.data={runs,tasks};state.activeRun=active;
  assert.equal(ctx.issueIdForRun(id),expected,id);
}
check([run('c','p'),run('p',null,'i')],[],null,'c','i');
check([run('c','p'),run('p','r'),run('r',null,'root')],[],null,'c','root');
check([run('c','missing')],[],null,'c',null);
check([run('a','b'),run('b','a')],[],null,'a',null);
check([run('c','p')],[],run('p',null,'active'),'c','active');
check([run('c','p'),run('p')],[{runId:'p',issueId:'task'}],null,'c','task');
check([run('c','p','direct'),run('p',null,'parent')],[{runId:'c',issueId:'task'}],null,'c','direct');
check([],[{runId:'absent',issueId:'task'}],null,'absent',null); // Source contract: missing run stops traversal.
check([run('c')],[],run('c',null,'stale-active'),'c',null); // Cached run wins, matching source.
const deep=Array.from({length:1000},(_,i)=>run(String(i),i<999?String(i+1):null,i===999?'deep':null));
check(deep,[],null,'0','deep');
vm.runInContext(extract('web/app/issues.js','mergeRunList'),ctx);
state.data.runs=[{id:'a',detail:'keep',status:'old'}];
const merged=ctx.mergeRunList([{id:'a',status:'new'},{id:'b'}]);
assert.equal(merged.find(r=>r.id==='a').detail,'keep');
assert.equal(merged.find(r=>r.id==='a').status,'new');
assert.equal(fileList('1521').length,2);
assert.ok(read('internal/httpapi/assistant_engine_codex.go').includes('params["excludeTurns"] = true'));
assert.ok(read('internal/httpapi/assistant_engine_codex_test.go').includes('TestCodexAppServerResumeWithoutHistory'));
for(const [file,token] of [['internal/repo/notifications.go','ResolveIssueIDInTx'],['internal/botinteraction/cards.go','repo.ResolveIssueIDForRun'],['internal/repo/run_issue_resolver.go','func ResolveIssueIDForRun'],['web/artifacts.css','.artifact-edit-textarea'],['webtest/tests/runs-actions.test.mjs',"base_sha256:'abcdef',content:'# Updated'"]])assert.ok(read(file).includes(token),`${file}: ${token}`);
let confirms=0;ctx.afConfirm=async options=>{confirms++;assert.equal(options.danger,true);return false};
vm.runInContext('let artifactEditState=null;'+extract('web/app/runs.js','confirmArtifactEditLeave'),ctx);
assert.equal(await ctx.confirmArtifactEditLeave(),true);assert.equal(confirms,0);
vm.runInContext('artifactEditState={dirty:true}',ctx);
assert.equal(await ctx.confirmArtifactEditLeave(),false);assert.equal(confirms,1);
ctx.afConfirm=async()=>true;
assert.equal(await ctx.confirmArtifactEditLeave(),true);
// Execute the actual source event handlers for close button, Escape and backdrop.
const handlers={},closeButton={};let closed=0;
const modal={open:true,querySelector:()=>closeButton,addEventListener:(name,fn)=>handlers[name]=fn,
  getBoundingClientRect:()=>({left:0,right:100,top:0,bottom:100}),close(){closed++;this.open=false;handlers.close()}};
ctx.$=selector=>selector==='#artifactModal'?modal:{replaceChildren(){}};
vm.runInContext('let artifactPreviewRequest=null;'+extract('web/app/runs.js','bindArtifactPreview'),ctx);
ctx.bindArtifactPreview();
for(const kind of ['button','cancel','backdrop']){
  for(const allow of [false,true]){
    vm.runInContext('artifactEditState={dirty:true}',ctx);modal.open=true;closed=0;
    ctx.afConfirm=async()=>allow;let prevented=false;
    if(kind==='button')await closeButton.onclick();
    if(kind==='cancel')handlers.cancel({preventDefault(){prevented=true}});
    if(kind==='backdrop')handlers.pointerdown({target:modal,clientX:-1,clientY:-1});
    await new Promise(resolve=>setImmediate(resolve));
    assert.equal(closed,allow?1:0,`${kind}: ${allow}`);
    if(kind==='cancel')assert.equal(prevented,true);
    if(!allow)assert.equal(vm.runInContext('artifactEditState.dirty',ctx),true);
  }
}
vm.runInContext('artifactEditState={dirty:false}',ctx);
let prevented=false;handlers.cancel({preventDefault(){prevented=true}});
assert.equal(prevented,false,'clean Escape uses native close');
console.log('PASS manifest hashes, parent chains (10 cases), mergeRunList, backend callers, editor CSS/save tests and dirty close/Escape/backdrop handlers');
