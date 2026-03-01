using System;
using System.Collections.Generic;
using System.Net.Http.Headers;
using Data;
using DefaultNamespace;
using UnityEngine;

public class PropData
{
    
    Dictionary<EPropCode, RoleProp> _mapProp = new();
    
    int hp;

    int mp;

    /// <summary>
    /// 韧性
    /// </summary>
    int tenacity;

    public int shield = 0;

    public int GetPropVal(EPropCode propCode)
    {
        if (propCode == EPropCode.HP)
        {
            return HP;
        }
        if (propCode == EPropCode.TENACITY)
        {
            return Tenacity;
        }
        if (propCode == EPropCode.MP)
        {
            return MP;
        }
        return _mapProp.TryGetValue(propCode, out var prop) ? prop.GetValue() : 0;
    }

    public void ModifyPropAddVal(EPropCode propCode, int value)
    {
        if (_mapProp.TryGetValue(propCode, out var prop))
        {
            prop.ModifyAdd1Param(value);
        }
    }


    public void ModifyPropBasedVal(EPropCode propCode, int value)
    {
        if (_mapProp.TryGetValue(propCode, out var prop))
        {
            prop.ModifyBaseVal(value);
        }
    }
    

    public int HP{
        get => hp;
        set => hp = value;
    }

    public int MP{
        get => mp;
        set => mp = value;
    }


    public int Tenacity{
        get => tenacity;
        set => tenacity = value;
    }

    public void ChangeMP(int val)
    {
        MP += val;
        MP = Math.Max(MP, 0);
    }

    public void ModifyPropMulVal(EPropCode propCode, float value)
    {
        if (_mapProp.TryGetValue(propCode, out var prop))
        {
            prop.ModifyMultParam(value);
        }
    }


    public int TenacityMax{
        get {
            return GetPropVal(EPropCode.TENACITY_MAX);
        }
    }

    public int MaxHP 
    {   
        get => GetPropVal(EPropCode.HP_MAX); 
    }

    /// <summary>
    /// 设置韧性为指定百分比.至少1点
    /// </summary>
    /// <param name="percent"></param>
    public void SetTenacityPercent(float percent)
    {
        tenacity = Mathf.CeilToInt(TenacityMax * percent);
    }

    /// <summary>
    /// 恢复至满韧性
    /// </summary>
    public void RecoverTenacity()
    {
        tenacity = TenacityMax;
    }

    /// <summary>
    /// 恢复至百分比韧性
    /// </summary>
    /// <param name="val"></param>
    public void RecoverTenactiyByPercent(float val)
    {
        int t = Mathf.CeilToInt(val * TenacityMax);
        tenacity = t;
    }

    /// <summary>
    /// 韧性百分比
    /// </summary>
    /// <returns></returns>
    public float GetTenacityPercent()
    {
        return (float)tenacity / TenacityMax;
    }

    internal float GetHPPercent()
    {
        return (float)hp / GetPropVal(EPropCode.HP_MAX);
    }

    public int Dodge{
        get => GetPropVal(EPropCode.DODGE);
    }

    public void Init(RoleBaseData roleData)
    {
        CRoleProp(EPropCode.HP_MAX, roleData.hp);
        CRoleProp(EPropCode.ATK, roleData.atk);
        CRoleProp(EPropCode.ARMOR, roleData.def);
        CRoleProp(EPropCode.TENACITY_MAX, roleData.tenacity);
        CRoleProp(EPropCode.TOUGHNESS, roleData.toughness);
        CRoleProp(EPropCode.DODGE, roleData.dodge);
        HP = roleData.hp;
        MP = 0;
        Tenacity = roleData.tenacity;
    }

    private void CRoleProp(EPropCode code, int baseValue)
    {
        var propData = new RoleProp(baseValue);
        _mapProp[code] = propData;
    }

    internal void ModifyHP(int v)
    {
        HP += v;
    }
}