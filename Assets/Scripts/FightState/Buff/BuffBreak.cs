using System;
using DefaultNamespace;
using UnityEngine;

public class BuffBreak : BuffBase
{
    float paramMul;
    public BuffBreak(BuffBaseData data, Character target, Character caster, int layer, float dur) : base(data, target, caster, layer, dur)
    {
        paramMul = data.data["val"].AsFloat;
    }

    public override void OnAdd()
    {
        base.OnAdd();
        //指定防御类型参数A增加add值,参数B增加mul值
        target.propData.ModifyPropAddVal(EPropCode.DMG_HURT_PARAM, Mathf.CeilToInt(paramMul * 100));
    }

    protected override void OnRemoved()
    {
        base.OnRemoved();
        target.propData.ModifyPropAddVal(EPropCode.DMG_HURT_PARAM, -1 *  Mathf.CeilToInt(paramMul * 100));
    }
}
