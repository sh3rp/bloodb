# bloodb

A **MongoDB-compatible database server** written from scratch in pure [Blood](https://blood-lang.org) — implementing BSON 1.1, the MongoDB Wire Protocol (`OP_MSG` Section Kind 0 & 1 + legacy `OP_QUERY`/`OP_REPLY`), full CRUD, secondary & unique indexing, query/update/aggregation pipelines, server-side cursors, concurrent multi-client TCP handling, and persistent Write-Ahead Log (WAL) crash recovery.

## Quickstart

Build and start `bloodb`:

```sh
cd bloodb
blood build --release -o bin/bloodb

# Start with persistent WAL storage in ./data on port 27017
./bin/bloodb --port 27017 --dbpath ./data

# Or run in pure in-memory mode
./bin/bloodb --port 27017 --memory
```

Connect using any MongoDB Wire Protocol client (`mongosh`, `pymongo`, Node `mongodb`, or [`blood-dbtest`](https://github.com/sh3rp/blood-dbtest)):

```sh
# Run the full 10-benchmark MongoDB performance suite against bloodb!
../blood-dbtest/bin/blood-dbtest mongodb://127.0.0.1:27017/perf_test
```

## MongoDB API Parity

### Wire Protocol
- **`OP_MSG` (opcode `2013`)**: Section Kind `0` (body document) and Section Kind `1` (document sequences used by official drivers for `insert`/`update`/`delete` batches), plus `moreToCome` and checksum flag handling.
- **Legacy `OP_QUERY` (opcode `2004`) -> `OP_REPLY` (opcode `1`)**: Supports legacy handshake (`isMaster` / `hello`) for broad driver & `mongosh` compatibility.
- **Concurrent Connections**: Multi-worker TCP server with `std.sync.Shared<std.sync.Mutex<Engine>>` and clean linear socket lifecycle.

### Supported Commands
- **Handshake & Diagnostics**: `hello`, `isMaster`, `ismaster`, `ping`, `buildInfo`, `serverStatus`, `hostInfo`, `connectionStatus`, `whatsmyuri`, `getParameter`, `getCmdLineOpts`, `endSessions`
- **Admin & Discovery**: `listDatabases`, `listCollections`, `create`, `drop`, `dropDatabase`, `dbStats`, `collStats`
- **CRUD**: `insert` (`ordered`, auto-`ObjectId`, `writeErrors`), `find` (`filter`, `projection`, `sort`, `skip`, `limit`, `batchSize`, `singleBatch`), `getMore`, `killCursors`, `update` (`multi`, `upsert`, `n`, `nModified`, `upserted`), `delete` (`limit: 0 | 1`), `findAndModify` (`remove`, `update`, `new`, `upsert`, `sort`, `fields`), `count`, `distinct`
- **Indexes**: `createIndexes` (single, compound, `unique: true` with `E11000 DuplicateKey` enforcement), `listIndexes`, `dropIndexes`
- **Aggregation**: `aggregate`

### Query, Update & Aggregation Operators
- **Query Filters**: `$eq`, `$ne`, `$gt`, `$gte`, `$lt`, `$lte`, `$in`, `$nin`, `$and`, `$or`, `$nor`, `$not`, `$exists`, `$type`, `$all`, `$size`, `$elemMatch`, `$regex`/`$options`, dot-notation nested paths, implicit array matching, projections, multi-key sorting.
- **Update Operators**: `$set`, `$unset`, `$inc`, `$mul`, `$min`, `$max`, `$rename`, `$setOnInsert`, `$currentDate`, `$push` (`$each`), `$addToSet` (`$each`), `$pop`, `$pull`, plus full-document replacement & upserts.
- **Aggregation Stages**: `$match`, `$project`, `$sort`, `$limit`, `$skip`, `$count`, `$unwind` (`preserveNullAndEmptyArrays`), `$addFields`/`$set`, `$unset`, `$group` (`$sum`, `$avg`, `$min`, `$max`, `$first`, `$last`, `$push`, `$addToSet`), and expressions (`$field`, `$add`, `$subtract`, `$multiply`, `$divide`, `$concat`, `$toLower`, `$toUpper`, `$size`, `$cond`).

### Storage & Persistence
- O(1) `_id` hash index + secondary hash-bucket indexes for fast indexed reads/updates/deletes.
- Append-only binary BSON Write-Ahead Log (`<dbpath>/wal.bldb`) with automatic replay and recovery on restart.

## Docker

Pull and run from the private registry (multi-arch `linux/amd64` and `linux/arm64`):

```sh
docker run -d --name bloodb \
  -p 27017:27017 \
  -v bloodb_data:/data \
  zoe.ts.shep.run:5000/bloodb:latest
```

Build locally from source:

```sh
docker build -t zoe.ts.shep.run:5000/bloodb:latest .
```

The container defaults to `--bind 0.0.0.0 --port 27017 --dbpath /data` (override flags after the image name, e.g. `--memory` for pure in-memory mode).

## Testing

```sh
blood test
```
