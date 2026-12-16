// Offline fixture. Never uses credentials or production services.
const test = require('node:test');
const assert = require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {sign,randomBytes,X509Certificate}=require('node:crypto');
const asn=require('asn1js');
const verify=require('./verify');
const seq=(...value)=>new asn.Sequence({value});
const set=(...value)=>new asn.Set({value});
const tagged=(tagNumber,child)=>new asn.Constructed({idBlock:{tagClass:3,tagNumber},value:[child]});
const octets=b=>new asn.OctetString({valueHex:b});
const en=value=>new asn.Enumerated({value});
const int=value=>new asn.Integer({value});
function record(packageName='com.example.sprout',locked=true){
 const signature=Buffer.from('e78d1bcbb82e544da469a85d5b4bdc9185b3efc93f4b7059c27eb96c1261429d','hex');
 const id=seq(set(seq(octets(Buffer.from(packageName)),int(1))),set(octets(signature)));
 const root=seq(octets(randomBytes(32)),new asn.Boolean({value:locked}),en(0),octets(randomBytes(32)));
 return seq(int(4),en(1),int(4),en(1),octets(randomBytes(32)),octets(Buffer.alloc(0)),seq(tagged(709,octets(id.toBER(false)))),seq(tagged(704,root)));
}
test('requires expected app and locked boot',()=>{
 for(const [name,locked,expected] of [['com.example.sprout',true,true],['unrelated',true,false],['com.example.sprout',false,false]]){
  assert.equal(verify.validApp(asn.fromBER(record(name,locked).toBER(false)).result),expected);
 }
});
test('signed request with temporary test trust anchor, payload binding and replay protection',async t=>{
 const cwd=fs.mkdtempSync(path.join(os.tmpdir(),'sprout-verify-'));
 t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
 const ssl=(...args)=>execFileSync(process.env.OPENSSL||'openssl',args,{cwd,stdio:'pipe'});
 const read=name=>fs.readFileSync(path.join(cwd,name),'utf8');
 const make=(id,extra)=>ssl('req','-new','-nodes','-newkey','ec','-pkeyopt','ec_paramgen_curve:prime256v1','-subj','/CN='+id,'-keyout',id+'.key','-out',id+'.pem',...extra);
 make('root',['-x509','-days','1','-addext','basicConstraints=critical,CA:TRUE']);
 make('app',[]);
 const ext=Buffer.from(record().toBER(false)).toString('hex');
 fs.writeFileSync(path.join(cwd,'ext.cnf'),'1.3.6.1.4.1.11129.2.1.17=DER:'+ext);
 ssl('x509','-req','-in','app.pem','-CA','root.pem','-CAkey','root.key','-CAcreateserial','-extfile','ext.cnf','-out','leaf.pem','-days','1');
 t.mock.method(global,'fetch',async url=>({ok:true,json:async()=>url.endsWith('/root')?[read('root.pem')]:{entries:{}}}));
 const chain=['leaf.pem','root.pem'].map(p=>new X509Certificate(read(p)).raw.toString('base64'));
 const timestamp=String(Date.now()),nonce=randomBytes(16).toString('base64');
 const signature=sign('sha256',Buffer.from('sprout-v1:'+timestamp+':'+nonce+':hello'),read('app.key')).toString('base64');
 const proof={timestamp,nonce,signature,chain};
 assert.equal(await verify.authenticate(proof,'modified'),null);
 assert.ok(await verify.authenticate(proof,'hello'));
 assert.equal(await verify.authenticate(proof,'hello'),null);
});
