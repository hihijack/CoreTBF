using System;
using System.Collections.Generic;
using System.Net.Http.Headers;
using Data;
using DefaultNamespace;
using Table.Data;
using UI;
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

        var prop = GetOrCrateRoleProp(propCode);
        return prop.GetValue();
    }

    private RoleProp GetOrCrateRoleProp(EPropCode propCode)
    {
        if (!_mapProp.TryGetValue(propCode, out var prop))
        {
            prop =  new RoleProp(0);
            CRoleProp(propCode, prop);
        }

        return prop;
    }

    public void ModifyPropAddVal(EPropCode propCode, int value)
    {
        var prop = GetOrCrateRoleProp(propCode);
        prop.ModifyAdd1Param(value);
    }


    public void ModifyPropBasedVal(EPropCode propCode, int value)
    {
        var prop = GetOrCrateRoleProp(propCode);
        prop.ModifyBaseVal(value);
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
        var prop = GetOrCrateRoleProp(propCode);
        prop.ModifyMultParam(value);
    }


    public int TenacityMax => GetPropVal(EPropCode.TENACITY_MAX);

    public int MaxHP => GetPropVal(EPropCode.HP_MAX);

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

    public int Dodge => GetPropVal(EPropCode.DODGE);

    public void Init(RoleCfg roleData)
    {
        CRoleProp(EPropCode.HP_MAX, new RolePropHpMax(roleData.Hp, this));
        CRoleProp(EPropCode.ATK_PHY, new RolePropAtk(0, this));
        CRoleProp(EPropCode.ATK_MAGIC, new RolePropAtkMagic(0, this));
        CRoleProp(EPropCode.ARMOR, roleData.Def);
        CRoleProp(EPropCode.TENACITY_MAX, roleData.Tenacity);
        CRoleProp(EPropCode.TOUGHNESS, roleData.Toughness);
        CRoleProp(EPropCode.Sen, roleData.Sen);
        CRoleProp(EPropCode.Blief, roleData.Blief);
        CRoleProp(EPropCode.Magic, roleData.Magic);
        CRoleProp(EPropCode.Str, roleData.Str);
        CRoleProp(EPropCode.Physique, roleData.Physique);
        CRoleProp(EPropCode.ATTACK_SPEED, new RolePropAtkSpeed(0, this));
        CRoleProp(EPropCode.CAST_SPEED, new RolePropAtkSpeed(0, this));
        CRoleProp(EPropCode.FIRE_RESIST, roleData.ResFire);
        CRoleProp(EPropCode.THUNDER_RESIST, roleData.ResThunder);
        CRoleProp(EPropCode.ICE_RESIST, roleData.ResIce);
        CRoleProp(EPropCode.MAGIC_RESIST, roleData.ResMagic);
        
        HP = GetPropVal(EPropCode.HP_MAX);
        MP = 0;
        Tenacity = GetPropVal(EPropCode.TENACITY_MAX);
    }

    private void CRoleProp(EPropCode code, int baseValue)
    {
        var propData = new RoleProp(baseValue);
        _mapProp[code] = propData;
    }
    
    private void CRoleProp(EPropCode code, RoleProp roleProp)
    {
        _mapProp[code] = roleProp;
    }

    internal void ModifyHP(int v)
    {
        HP += v;
    }
}