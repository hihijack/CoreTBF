// 配置表自定义函数汇总
// file generator by Sheet tool
// -----------------------------
using System;
using System.Collections.Generic;
using Table.Data;

namespace Project
{
    /// <summary>
    /// TableFun的泛型实现
    /// </summary>
    public partial class TableFun
    {
        public static Dictionary<int, IGenericFun> _funDict = new Dictionary<int, IGenericFun>();
        
        public interface IGenericFun
        {
        }

    }
}
        