// The room is the sole transport. Driver IDs and game payloads are the only
// information sent to other clients. No signalling or peer address exchange.
const capacity = 8;
export default {
    fetch(request, env) {
        const route = /^\/v2\/([A-HJ-KM-NP-TV-Z0-9]{12})\/(host|guest)$/.exec(new URL(request.url).pathname);
        if (!route) return new Response("Room code required",{status:404});
        if (request.method !== "GET" || request.headers.get("Upgrade")?.toLowerCase() !== "websocket")
            return new Response("WebSocket required",{status:426});
        if (route[2] === "host" && env.HOST_KEY && request.headers.get("Authorization") !== "Bearer "+env.HOST_KEY)
            return new Response("Host key required",{status:403});
        const room = env.ROOMS.get(env.ROOMS.idFromName("v2/"+route[1]));
        return room.fetch(new Request("https://room.internal/"+route[2],{headers:{Upgrade:"websocket"}}));
    }
};

export class RaceRoom {
    constructor(ctx) { this.ctx = ctx; }
    socket(id) { return this.ctx.getWebSockets(String(id)).find(ws=>ws.readyState === 1); }
    roster() {
        return this.ctx.getWebSockets().filter(ws=>ws.readyState === 1)
            .map(ws=>this.ctx.getTags(ws)[0]).sort().join("");
    }
    broadcast(data, except) {
        for (const ws of this.ctx.getWebSockets()) {
            if (ws !== except && ws.readyState === 1) this.deliver(ws,data);
        }
    }
    deliver(ws,data) {
        try { ws.send(data); } catch { try { ws.close(1011,"Connection lost"); } catch {} }
    }
    fetch(request) {
        const hosting = new URL(request.url).pathname === "/host";
        const host = this.socket(0);
        let seat = 0;
        if (hosting) {
            if (this.ctx.getWebSockets().length) return new Response("Room unavailable",{status:409});
        } else {
            if (!host || host.deserializeAttachment()?.locked) return new Response("Room unavailable",{status:409});
            for (seat=1; seat<capacity && this.socket(seat); ++seat) {}
            if (seat === capacity) return new Response("Room full",{status:409});
        }
        const [client,server] = Object.values(new WebSocketPair());
        this.ctx.acceptWebSocket(server,[String(seat)]);
        server.send("@"+seat);
        this.broadcast("+"+this.roster());
        return new Response(null,{status:101,webSocket:client});
    }
    webSocketMessage(sender,data) {
        const id = this.ctx.getTags(sender)[0];
        const host = this.socket(0);
        if (!host) return;
        const state = host.deserializeAttachment() ?? {};
        // An acknowledgement fences each sender's ordered stream. Bytes
        // queued during a previous race cannot spill into the next grid.
        const inRound = state.locked && sender.deserializeAttachment()?.joined === state.round;
        if (typeof data !== "string") {
            if (data.byteLength !== 36) { sender.close(1008,"Invalid movement"); return; }
            if (!inRound) return;
            const frame = new Uint8Array(37);
            frame[0] = Number(id);
            frame.set(new Uint8Array(data),1);
            this.broadcast(frame,sender);
            return;
        }
        if (data === "!" && id === "0") {
            const seats = this.roster();
            if (seats.length >= 2 && !state.locked) {
                const round = (state.round ?? 0)+1;
                sender.serializeAttachment({locked:true,round});
                this.broadcast("!"+round+":"+seats);
            } else { sender.send("?"); }
            return;
        }
        if (data === "^" && id === "0" && state.locked) {
            sender.serializeAttachment({locked:false,round:state.round});
            this.broadcast("="+this.roster());
            return;
        }
        if (data.startsWith("=")) {
            if (state.locked && data === "="+state.round) {
                sender.serializeAttachment({...sender.deserializeAttachment(),joined:state.round});
            }
            return;
        }
        if (id === "0" && /^~[1-7]$/.test(data)) {
            this.socket(data[1])?.close(1000,"Driver timed out"); return;
        }
        const dest = data[0], body = data.slice(1);
        if (body.length >= 8192 || !body.startsWith("{") ||
            !(id === "0" ? /^[*0-7]$/.test(dest) : dest === "0")) {
            sender.close(1008,"Invalid race message"); return;
        }
        if (!inRound && (state.locked || id !== "0")) return;
        if (dest === "*") this.broadcast(id+body,sender);
        else {
            const ws = this.socket(dest);
            if (ws) this.deliver(ws,id+body);
        }
    }
    webSocketClose(sender) {
        const id = this.ctx.getTags(sender)[0];
        try { sender.close(1000,"Left room"); } catch {}
        if (id === "0") {
            for (const ws of this.ctx.getWebSockets()) if (ws !== sender && ws.readyState === 1) ws.close(1000,"Host left");
        } else if (this.socket(0)?.deserializeAttachment()?.locked) {
            this.broadcast("-"+id,sender);
        } else {
            this.broadcast("+"+this.roster(),sender);
        }
    }
    webSocketError(sender) { this.webSocketClose(sender); }
}
