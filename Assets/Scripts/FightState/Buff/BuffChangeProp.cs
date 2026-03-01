using DefaultNamespace;

/// <summary>
/// buff-改变属性
/// </summary>
public class BuffChangeProp : BuffBase
{

    EPropCode propCode;
    int paramAdd;
    float paramMul;

    public BuffChangeProp(BuffBaseData data, Character target, Character caster, int layer, float dur) : base(data, target, caster, layer, dur)
    {
        propCode = (EPropCode)data.data["prop"].AsInt;
        paramAdd = data.data["valAdd"].AsInt;
        paramMul = data.data["valMul"].AsFloat;
    }

    public override void OnAdd()
    {
        base.OnAdd();
        target.propData.ModifyPropAddVal(propCode, paramAdd);
        target.propData.ModifyPropMulVal(propCode, paramMul);
    }

    protected override void OnRemoved()
    {
        base.OnRemoved();
        target.propData.ModifyPropAddVal(propCode, -1 * paramAdd);
        target.propData.ModifyPropMulVal(propCode, -1 * paramMul);
    }
}
