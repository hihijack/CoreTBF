#if !UNITY_EDITOR && !SERVER_FIGHT
using UnityEngine;
#endif
using System;
using System.Collections.Generic;
using System.IO;
using ProtoBuf;
#if !SERVER_FIGHT
using UniCore;
using UnityEngine;
#else
using System.Collections.Generic;
using System.Reflection;
#endif

namespace Table.Data
{
    /// <summary>
    /// tableIdx.bytes解析器
    /// </summary>
    public class TableIdxParser : IDisposable
    {
        #region 二进制流读取相关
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
        // 表格索引偏移: id - 偏移
        private int _headerZoneSize = 0;
        private Dictionary<int, uint> _tableIdxOffsetMap = null;
        #endregion
        
        #region 初始化
        //这里对于ServerFight下，其实是同步的
        public void InitAsync(Action callback = null)
        {
            ResetStream(() =>
            {
                ReadAllIdxDataHeader();
                callback?.Invoke();
            });
        }
        #endregion
        
        #region 读取二进制
        // 真机上使用的tableIdx.bytes文件
        private const string TABLE_IDX_FILE_NAME = "tableIdx.bytes";
#if UNITY_EDITOR
        string GetTableIdxPathInEdit()
        {
            return $"{Application.dataPath}/GameRes/Table/{TABLE_IDX_FILE_NAME}";
        }
#endif
        
#if SERVER_FIGHT
        string GetTablePathInServerFight()
        {
            //获取dll所在目录
            var tableIdxRootPath = Path.Combine(Fight.Logic.General.ServerFightNode.ConfigRoot, "Table", TABLE_IDX_FILE_NAME);
            Console.WriteLine($"dll加载table索引配置路径：{tableIdxRootPath}");
            return tableIdxRootPath;
        }
#endif

        
#if UNITY_WEBGL
        string GetTablePathInWebGL()
        {
            return $"StreamingAssets/{TABLE_IDX_FILE_NAME}";
        }
#endif
        
        //重置流
        public void ResetStream(Action callback)
        {
            Dispose();
#if UNITY_EDITOR
            var path = GetTableIdxPathInEdit();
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
            AssetManager.Instance.LoadAssetAsync(TABLE_IDX_FILE_NAME, AssetCachePolicy.DontCache, null, typeof(TextAsset), (loadedAsset) => {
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
            _headerZoneSize = 0;
        }
        
        //读取约定的文件头
        void ReadAllIdxDataHeader()
        {
            var headerLen = _reader.ReadInt32();
            var headerBin = _reader.ReadBytes(headerLen);
            // TODO GC Alloc
            // ReadOnlyMemory<byte> readOnlyMemory = new ReadOnlyMemory<byte>(headerBin);
            var ms = new MemoryStream(headerBin);
            TableIdxHeader tableIdxHeader = Serializer.Deserialize<TableIdxHeader>(ms);
            _tableIdxOffsetMap = tableIdxHeader.IdxOffset;
            _headerZoneSize = 4 + headerLen;
        }

        //测试接口：遍历所有表格索引数据偏移，以读取所有表格索引数据
        public void TestForeachIdxOffset(Action<int, uint> callback)
        {
            if (callback == null) return;
            foreach (var kv in _tableIdxOffsetMap)
            {
                callback(kv.Key, kv.Value);
            }
        }

        public ITableData ReadIdxDataAndCache(int id)
        {
            if (!_tableIdxOffsetMap.TryGetValue(id, out var offset))
                return null;

            _reader.BaseStream.Seek(_headerZoneSize + offset, SeekOrigin.Begin);
            var len = _reader.ReadInt32();
            var bin = _reader.ReadBytes(len);

            var typeData = id / 10000;
            PBEnumIdxDataType type = (PBEnumIdxDataType)typeData;
            switch (type)
            {
                case PBEnumIdxDataType.TableIdArray:
                    return ReadIdxDataByType<TableIdArray>(len, bin);
                case PBEnumIdxDataType.TableStringIdArray:
                    return ReadIdxDataByType<TableStringIdArray>(len, bin);
                case PBEnumIdxDataType.TableComplexIdMap:
                    return ReadIdxDataByType<TableComplexIdMap>(len, bin);
                case PBEnumIdxDataType.TableSingleIdMap:
                    return ReadIdxDataByType<TableSingleIdMap>(len, bin);
                case PBEnumIdxDataType.TableCollectIdIntMap:
                    return ReadIdxDataByType<TableCollectIdIntMap>(len, bin);
                case PBEnumIdxDataType.TableCollectIdIntMapNest1:
                    return ReadIdxDataByType<TableCollectIdIntMapNest1>(len, bin);
                case PBEnumIdxDataType.TableCollectIdIntMapNest2:
                    return ReadIdxDataByType<TableCollectIdIntMapNest2>(len, bin);
                case PBEnumIdxDataType.TableCollectIdStrMap:
                    return ReadIdxDataByType<TableCollectIdStrMap>(len, bin);
                case PBEnumIdxDataType.TableCollectIdStrMapNest1:
                    return ReadIdxDataByType<TableCollectIdStrMapNest1>(len, bin);
                case PBEnumIdxDataType.TableCollectIdStrMapNest2:
                    return ReadIdxDataByType<TableCollectIdStrMapNest2>(len, bin);
            }
            return null;
        }

        T ReadIdxDataByType<T>(int len, byte[] bin)
        {
            var ms = new MemoryStream(bin);
            return Serializer.Deserialize<T>(ms);
        }
        #endregion
    }
}