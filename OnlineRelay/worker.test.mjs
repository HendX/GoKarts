import {test} from "node:test";
import assert from "node:assert/strict";
import relay, {RaceRoom} from "./worker.mjs";

function runtime() {
    const original = [globalThis.Response,globalThis.WebSocketPair];
    globalThis.Response = class {
        constructor(body,init) { this.body = body; Object.assign(this,init); }
    };
    globalThis.WebSocketPair = class {
        constructor() {
            const client = {messages:[]};
            const server = {
                readyState:1,
                send(value) { client.messages.push(value); },
                close() { if (this.readyState === 1) { this.readyState = 3; this.closed(); } },
                serializeAttachment(value) { this.state = value; },
                deserializeAttachment() { return this.state; }
            };
            client.send = data=>server.received(data);
            client.close = ()=>server.close();
            return [client,server];
        }
    };
    const rooms = new Map();
    const env = {HOST_KEY:"example_host_key",ROOMS:{idFromName:name=>name,get(id) {
        if (rooms.has(id)) return rooms.get(id);
        const sockets = new Map();
        const room = new RaceRoom({
            getTags:socket=>sockets.get(socket),
            getWebSockets:tag=>[...sockets.keys()].filter(s=>!tag || sockets.get(s).includes(tag)),
            acceptWebSocket(socket,tags) {
                sockets.set(socket,tags);
                socket.received = data=>room.webSocketMessage(socket,data);
                socket.closed = ()=>{ room.webSocketClose(socket); sockets.delete(socket); };
            }
        });
        const stub = {fetch(request) {
            assert.deepEqual([...request.headers.keys()],["upgrade"]);
            return room.fetch(request);
        }};
        rooms.set(id,stub); return stub;
    }}};
    function connect(role,code="ABCDE2345678",key=env.HOST_KEY) {
        const headers = {Upgrade:"websocket","CF-Connecting-IP":"192.0.2.1"};
        if (key) headers.Authorization = "Bearer "+key;
        return relay.fetch(new Request("https://test.invalid/v2/"+code+"/"+role,{headers}),env);
    }
    return {connect,restore() { [globalThis.Response,globalThis.WebSocketPair] = original; }};
}

test("eight seats, atomic roster lock, independent rooms and guest departure",()=>{
    const r = runtime();
    try {
        assert.equal(r.connect("guest").status,409);
        assert.equal(r.connect("host",undefined,"").status,403);
        const host = r.connect("host").webSocket;
        assert.equal(r.connect("host").status,409);
        assert.equal(r.connect("guest","0123456789AB").status,409);
        const guests = Array.from({length:7},()=>r.connect("guest").webSocket);
        assert.equal(r.connect("guest").status,409);
        assert.deepEqual(host.messages.slice(0,2),["@0","+0"]);
        for (let i=0;i<7;i++) assert.equal(guests[i].messages[0],"@"+(i+1));
        guests[3].close();
        assert.equal(host.messages.at(-1),"+0123567");
        const replacement = r.connect("guest").webSocket;
        assert.equal(replacement.messages[0],"@4");
        host.send("!");
        assert.equal(guests[0].messages.at(-1),"!1:01234567");
        replacement.close(); assert.equal(host.messages.at(-1),"-4");
        assert.equal(r.connect("guest").status,409);
        host.send("^");
        assert.equal(guests[0].messages.at(-1),"=0123567");
        assert.equal(r.connect("guest").status,101);
        host.send("!"); assert.equal(host.messages.at(-1),"!2:01234567");
        host.close();
        assert.equal(r.connect("guest").status,409);
    } finally { r.restore(); }
});

test("movement fans out once to other drivers and directed replies go only to their seat",()=>{
    const r = runtime();
    try {
        const host = r.connect("host").webSocket, a = r.connect("guest").webSocket, b = r.connect("guest").webSocket;
        host.send("!");
        for (const driver of [host,a,b]) driver.send("=1");
        const sample = new Uint8Array(36).fill(17);
        const before = a.messages.length;
        a.send(sample.buffer);
        assert.equal(a.messages.length,before);
        for (const client of [host,b]) assert.deepEqual([...client.messages.at(-1)],[1,...sample]);
        a.send('0{"ready":{}}'); assert.equal(host.messages.at(-1),'1{"ready":{}}');
        const otherMessages = b.messages.length;
        host.send('1{"pong":{}}'); assert.equal(a.messages.at(-1),'0{"pong":{}}');
        assert.equal(b.messages.length,otherMessages);
        host.send('*{"green":{}}'); assert.equal(b.messages.at(-1),'0{"green":{}}');
    } finally { r.restore(); }
});

test("round changes keep the sockets and exclude updates queued in the old race",()=>{
    const r = runtime();
    try {
        const host = r.connect("host").webSocket, guest = r.connect("guest").webSocket;
        host.send("!"); host.send("=1"); guest.send("=1");
        guest.send('0{"finish":{}}'); assert.equal(host.messages.at(-1),'1{"finish":{}}');
        host.send("^"); assert.equal(guest.messages.at(-1),"=01");
        host.send("!"); assert.equal(guest.messages.at(-1),"!2:01");
        const before = host.messages.length;
        guest.send(new ArrayBuffer(36)); guest.send('0{"finish":{}}');
        guest.send("=1"); guest.send('0{"ready":{}}');
        assert.equal(host.messages.length,before);
        guest.send("=2"); guest.send('0{"ready":{}}');
        assert.equal(host.messages.at(-1),'1{"ready":{}}');
    } finally { r.restore(); }
});
