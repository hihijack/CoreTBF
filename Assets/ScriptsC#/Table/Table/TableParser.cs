using System.Collections.Generic;
using System.IO;
using System.Linq;
using ProtoBuf;
using Table.Data;
using UniCore;
#if !SERVER_FIGHT
using System;
using UnityEngine;
#else
using System.Collections.Generic;
using System.Reflection;
#endif


namespace Project
{
    /// <summary>
    /// table.bytes解析器
    /// </summary>
    public class TableParser : IDisposable
    {
#if UNITY_EDITOR || UNITY_ANDROID || UNITY_IOS || UNITY_WEBGL || SERVER_FIGHT
        //编辑器和运行时都下默认将整个二进制内容缓存到内存中，再持续读取
        //后续可以优化Android和iOS，动态读取内存
        //以避免运行时导表因持有table.bytes文件句柄而无法覆写
        bool bCacheInMemory = true;
#else
        bool bCacheInMemory = false;
#endif
        private Stream _stream;
        private BinaryReader _reader;

        private int _headerZoneSize = 0;
        //表格偏移记录
        private Dictionary<string, uint> _tableOffset = null;

        public class TableHeaderCache
        {
            public Dictionary<int, int> RecordOffset;
            public long tableContentOffset;
        }

        // 表头记录
        private Dictionary<string, TableHeaderCache> _tableHeaderCaches = null;

        // 真机上使用的table.bytes文件
        private const string TABLE_FILE_NAME = "table.bytes";
#if UNITY_EDITOR
        string GetTablePathInEdit()
        {
           return $"{Application.dataPath}/GameRes/Table/{TABLE_FILE_NAME}";
        }
#endif

#if SERVER_FIGHT
        string GetTablePathInServerFight()
        {
            //获取dll所在目录
            var loc = Fight.Logic.General.ServerFightNode.ConfigRoot;
            Console.WriteLine($"执行dll的路径：{loc}");
            var tableRootPath = Path.Combine(Path.GetDirectoryName(loc), "Table", TABLE_FILE_NAME);
            Console.WriteLine($"dll加载table配置路径：{tableRootPath}");
            return tableRootPath;
        }
#endif
        
#if UNITY_WEBGL
        string GetTablePathInWebGL()
        {
            return $"StreamingAssets/{TABLE_FILE_NAME}";
        }
#endif

        //重置流
        public void ResetStream(Action callback)
        {
            Dispose();
#if UNITY_EDITOR
            var path = GetTablePathInEdit();
            _stream = new FileStream(path, FileMode.Open);
            _reader = new BinaryReader(_stream);
            if (bCacheInMemory)
            {
                byte[] allBytes = _reader.ReadBytes((int)_stream.Length);
                _stream.Close();
                _reader.Close();
                _stream = new MemoryStream(allBytes);
                _reader = new BinaryReader(_stream);
            }
            callback?.Invoke();
#elif SERVER_FIGHT
            var path = GetTablePathInServerFight();
            _stream = new FileStream(path, FileMode.Open);
            _reader = new BinaryReader(_stream);
            if (bCacheInMemory)
            {
                byte[] allBytes = _reader.ReadBytes((int)_stream.Length);
                _stream.Close();
                _reader.Close();
                _stream = new MemoryStream(allBytes);
                _reader = new BinaryReader(_stream);
            }
            callback?.Invoke();
#else
            AssetManager.Instance.LoadAssetAsync(TABLE_FILE_NAME, AssetCachePolicy.DontCache, null, typeof(TextAsset), (loadedAsset) => {
                var allBytes = (loadedAsset.AssetObject as TextAsset).bytes;
                _reader?.Close();
                _stream?.Close();
                _stream = new MemoryStream(allBytes);
                _reader = new BinaryReader(_stream);
                callback?.Invoke();
            });
#endif
        }

        public void Dispose()
        {
            _reader?.Close();
            _stream?.Close();
            _reader = null;
            _stream = null;
            _tableOffset = null;
            _headerZoneSize = 0;
            _tableHeaderCaches = null;
        }

        //这里对于ServerFight下，其实是同步的
        public void InitAsync(Action callback = null)
        {
            ResetStream(() =>
            {
                _tableHeaderCaches = new Dictionary<string, TableHeaderCache>();
                ReadAllTableHeader();
                callback?.Invoke();
            });
        }

        //读取约定的文件头
        void ReadAllTableHeader()
        {
            var headerLen = _reader.ReadInt32();
            var headerBin = _reader.ReadBytes(headerLen);
            // TODO GC Alloc
            // ReadOnlyMemory<byte> readOnlyMemory = new ReadOnlyMemory<byte>(headerBin);
            var ms = new MemoryStream(headerBin);
            // UnityEngine.Profiling.Profiler.BeginSample("TableCache: All Table Header Deserialize ");
            AllTableInfo allTableInfo = Serializer.Deserialize<AllTableInfo>(ms);
            // UnityEngine.Profiling.Profiler.EndSample();
            _tableOffset = allTableInfo.TableOffset;
            _headerZoneSize = 4 + headerLen;
        }
        
        TableHeaderCache ReadTableFromCache(string tableName)
        {
            if (_tableHeaderCaches.TryGetValue(tableName, out TableHeaderCache tableHeaderInfo))
                return tableHeaderInfo;
            if (!_tableOffset.TryGetValue(tableName, out uint offset))
                return null;

            //将文件指针移动最前面，跳过表头，再偏移到目标表的位置
            _stream.Seek(_headerZoneSize + offset, SeekOrigin.Begin);
            //读取表头数据
            var headerLen = _reader.ReadInt32();
            var headerBin = _reader.ReadBytes(headerLen);
            // TODO GC Alloc
            // ReadOnlyMemory<byte> readOnlyMemory = new ReadOnlyMemory<byte>(headerBin);
            var ms = new MemoryStream(headerBin);
            // UnityEngine.Profiling.Profiler.BeginSample("TableCache: Table Header Deserialize " + tableName);
            TableHeader tableHeader = Serializer.Deserialize<TableHeader>(ms);
            // UnityEngine.Profiling.Profiler.EndSample();
            var tCache = new TableHeaderCache();
            tCache.RecordOffset = tableHeader.RecordOffset;
            tCache.tableContentOffset = _stream.Position;
            _tableHeaderCaches.Add(tableName, tCache);
            return tCache;
        }

        public T ReadTableRecord<T>(string tableName, int id) where T : class, IExtensible
        {
            var tCache = ReadTableFromCache(tableName);
            if (!tCache.RecordOffset.TryGetValue(id, out int offset))
                return null;
            _stream.Seek(tCache.tableContentOffset + offset, SeekOrigin.Begin);
            var recordLen = _reader.ReadInt32();
            var recordBin = _reader.ReadBytes(recordLen);
            // TODO GC Alloc
            // ReadOnlyMemory<byte> readOnlyMemory = new ReadOnlyMemory<byte>(recordBin);
            var ms = new MemoryStream(recordBin);
            T record = Serializer.Deserialize<T>(ms);
            return record;
        }

        //预热表格，为了触发：
        //1. 表头的读取
        //2. 该表的pb内部类型反射信息的构建
        public bool WarmupTable<T>(string tableName) where T : class, IExtensible
        {
            var tCache = ReadTableFromCache(tableName);
            if(tCache == null || tCache.RecordOffset == null || tCache.RecordOffset.Count == 0)
                return false;
            var first = tCache.RecordOffset.First();
            var id = first.Key;
            var ret = ReadTableRecord<T>(tableName, id);
            return ret != null;
        }

        /// <summary>
        /// 遍历读取所有表的所有字段，触发外部缓存
        /// </summary>
        /// <param name="tableName"></param>
        /// <param name="cbFun"></param>
        public void ReadAllTable(Action<Dictionary<int, ITableData>, int, ITableData> cbFun)
        {
            foreach (var KV in Tb.TbType)
            {
                var tableName = KV.Key;
                var tableType = KV.Value;
                var tHeaderCache = ReadTableFromCache(tableName);
                if (tHeaderCache == null)
                    continue;
                foreach (var v in tHeaderCache.RecordOffset)
                {
                    var tid = v.Key;
                    var offset = v.Value;
                    _stream.Seek(tHeaderCache.tableContentOffset + offset, SeekOrigin.Begin);
                    var recordLen = _reader.ReadInt32();
                    var recordBin = _reader.ReadBytes(recordLen);
                    var ms = new MemoryStream(recordBin);
                    ITableData record = (ITableData)Serializer.Deserialize(tableType, ms);
                    var accessor = Tb.TbAccessors[tableName];
                    if (accessor != null)
                    {
                        var cacheDict = accessor._data;
                        cbFun?.Invoke(cacheDict, tid, record);
                    }
                }
            }
        }

        public void ForEachTableRecord<T>(string tableName, Action<int, T> cbFun) where T : class, IExtensible
        {
            var tCache = ReadTableFromCache(tableName);
            if (tCache == null)
            {
#if UNITY_EDITOR
                Debug.LogError($"找不到表格 : {tableName}");
#endif
            }

            foreach (var v in tCache.RecordOffset)
            {
                var tid = v.Key;
                var offset = v.Value;
                _stream.Seek(tCache.tableContentOffset + offset, SeekOrigin.Begin);
                var recordLen = _reader.ReadInt32();
                var recordBin = _reader.ReadBytes(recordLen);
                var ms = new MemoryStream(recordBin);
                T record = Serializer.Deserialize<T>(ms);
                cbFun?.Invoke(tid, record);
            }
        }
    }
}