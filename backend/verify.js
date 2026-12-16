const { X509Certificate, verify, createHash } = require('node:crypto');
const { fromBER } = require('asn1js');

// Current signing certificate of the owner's APK. Update when rotating keys.
const signer='e78d1bcbb82e544da469a85d5b4bdc9185b3efc93f4b7059c27eb96c1261429d';
const app='com.example.sprout';
const oid='1.3.6.1.4.1.11129.2.1.17';
let trust;
const seen=new Map();
async function googleTrust(){
  if(trust && trust.until>Date.now())return trust;
  const [roots,status]=await Promise.all(['root','status'].map(async path=>{
    const r=await fetch('https://android.googleapis.com/attestation/'+path,{signal:AbortSignal.timeout(6000)});
    if(!r.ok)throw Error('trust');
    return r.json();
  }));
  if(!status.entries||!roots.length)throw Error('trust');
  trust={until:Date.now()+3600000,roots:roots.map(p=>new X509Certificate(p)),revoked:status.entries};
  return trust;
}
function parse(bytes){
  const {offset,result}=fromBER(bytes);
  if(offset!==bytes.byteLength)throw Error('DER');
  return result;
}
const children=x=>x.valueBlock.value;
const bytes=x=>Buffer.from(x.valueBlock.valueHexView);
const number=x=>x.valueBlock.valueDec;
const tagged=(x,n)=>children(x).find(e=>e.idBlock.tagClass===3&&e.idBlock.tagNumber===n);
function extension(cert){
  const tbs=children(parse(cert.raw))[0];
  const exts=tagged(tbs,3);
  if(!exts)return;
  const ext=children(children(exts)[0]).find(x=>children(x)[0].valueBlock.toString()===oid);
  return ext && parse(bytes(children(ext).at(-1)));
}
function validApp(record){
  const desc=children(record);
  if(![1,2].includes(number(desc[1]))||![1,2].includes(number(desc[3])))return false;
  const root=children(children(tagged(desc[7],704))[0]);
  if(root[1].valueBlock.value!==true||number(root[2])!==0)return false;
  const application=children(parse(bytes(children(tagged(desc[6],709))[0])));
  const packages=children(application[0]),signatures=children(application[1]);
  return packages.length===1 && bytes(children(packages[0])[0]).toString()===app &&
    signatures.length===1 && bytes(signatures[0]).toString('hex')===signer;
}

async function authenticate(proof,payload){
  if(!proof||typeof payload!=='string'||payload.length>4200000)return null;
  const {timestamp,nonce,signature,chain}=proof;
  if(!Array.isArray(chain)||chain.length<2||chain.length>8||
     chain.some(c=>typeof c!=='string'||c.length>16000)||
     !/^\d{13}$/.test(timestamp)||Math.abs(Date.now()-Number(timestamp))>120000||
     !/^[a-zA-Z0-9+/]{22}==$/.test(nonce)||typeof signature!=='string'||signature.length>140)return null;
  const certs=chain.map(c=>new X509Certificate(Buffer.from(c,'base64')));
  const leaf=certs[0];
  if(leaf.ca||leaf.publicKey.asymmetricKeyType!=='ec'||!verify('sha256',Buffer.from('sprout-v1:'+timestamp+':'+nonce+':'+payload),leaf.publicKey,Buffer.from(signature,'base64')))return null;
  const {roots,revoked}=await googleTrust();
  if(!roots.some(root=>root.raw.equals(certs.at(-1).raw)))return null;
  for(let i=certs.length-1;i>=0;i--){
    const c=certs[i],parent=certs[i+1];
    if(Date.parse(c.validFrom)>Date.now()||Date.parse(c.validTo)<Date.now()||
      revoked[c.serialNumber.toLowerCase().replace(/^0+/,'')])return null;
    if(parent&&(!parent.ca||!c.checkIssued(parent)||!c.verify(parent.publicKey)))return null;
    // Refuse delegated attestations: only accept the Google-attested signing leaf.
    if(i>0&&extension(c))return null;
  }
  if(!validApp(extension(leaf)))return null;
  const id=createHash('sha256').update(leaf.raw).digest('hex');
  for(const [k,expiry] of seen)if(expiry<Date.now())seen.delete(k);
  if(seen.has(id+nonce))return null;
  seen.set(id+nonce,Number(timestamp)+120000);
  return id;
}
module.exports={authenticate,googleTrust,extension,validApp};
