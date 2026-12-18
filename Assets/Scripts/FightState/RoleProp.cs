using System;

/// <summary>
/// 角色属性数据
/// </summary>
public class RoleProp
{
    /// <summary>
    /// 基础值
    /// </summary>
    protected int baseVal;
        
    /// <summary>
    /// 加区1参数
    /// </summary>
    private int add1Param;
        
    /// <summary>
    /// 乘区参数
    /// </summary>
    private float mulParam;


    protected PropData propData;
    
    public RoleProp(int baseVal)
    {
        this.baseVal = baseVal;
        add1Param = 0;
        mulParam = 1;
    }

    public RoleProp(int baseVal, PropData propData)
    {
        this.baseVal = baseVal;
        add1Param = 0;
        mulParam = 1;
        this.propData = propData;
    }
    
    public virtual int GetValue()
    {
        return UnityEngine.Mathf.CeilToInt((GetBaseVal() + add1Param) * mulParam);
    }

    protected virtual int GetBaseVal()
    {
        return baseVal;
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