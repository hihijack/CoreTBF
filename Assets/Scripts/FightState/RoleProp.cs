using System;

namespace DefaultNamespace
{
    /// <summary>
    /// 角色属性数据
    /// </summary>
    public class RoleProp
    {
        /// <summary>
        /// 基础值
        /// </summary>
        int baseVal;
        
        /// <summary>
        /// 加区1参数
        /// </summary>
        int add1Param;
        
        /// <summary>
        /// 乘区参数
        /// </summary>
        float mulParam;


        public RoleProp(int baseVal)
        {
            this.baseVal = baseVal;
            add1Param = 0;
            mulParam = 1;
        }

        public int GetValue()
        {
            return UnityEngine.Mathf.CeilToInt((baseVal + add1Param) * mulParam);
        }
        
        public void ModifyAdd1Param(int valModify)
        {
            add1Param += valModify;
        }

        public void ModifyBaseVal(int valModify)
        {
            baseVal += valModify;
        }

        public void ModifyMultParam(float valModify)
        {
            mulParam += valModify;
            mulParam = Math.Max(mulParam, 0);
        }
    }
}