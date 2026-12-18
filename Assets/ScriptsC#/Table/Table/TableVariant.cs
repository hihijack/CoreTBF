using System.Collections.Generic;
using Table.Data;

namespace Project
{
    /// <summary>
    /// 一个表格变体条目
    ///     即某个表格的某条数据的变体数据
    /// </summary>
    public class ITableVariant
    {
        
    }

    /// <summary>
    /// 表格变体条目
    ///     外部可握有groupId作为组key，映射多个不同表格的条目变体数据
    ///     groupId常用于比如战斗单位的id，表现专属于该战斗单位的某个表格的某条数据的变体
    ///     需要手动注册和注销
    ///     需要专属的获取接口，而不能直接通过 Tb.xxxTable[id] 来访问
    /// </summary>
    public class TableVariantGroup
    {
        //变体组id
        public int GroupId;
        //变体配置条目 <表格名, <表格id, 变体数据（即单条配置）>>
        public Dictionary<string, Dictionary<int, ITableVariant>> VariantMap = new Dictionary<string, Dictionary<int, ITableVariant>>();
    }

    public class TableVariantGroupMgr
    {
        public static TableVariantGroupMgr Instance { get; } = new TableVariantGroupMgr();
        private Dictionary<int, TableVariantGroup> _groupMap = new Dictionary<int, TableVariantGroup>();
    }
}