using System;
using System.Collections.Generic;
using Data;
using DefaultNamespace;
using DG.Tweening;
using Sirenix.Serialization;
using Table.Data;
using UI;
using UnityEngine;
using UnityEngine.Accessibility;
using Object = UnityEngine.Object;
using Random = System.Random;

public enum ECamp
{
    Ally,
    Enemy
}

public enum ECharacterState
{
    Stiff,
    Wait,
    Def,
    Power,
    Acting, //正在行动,非等待或防御或蓄力
    Dying, //濒死
    Dead //完全死亡
}

public struct DmgData
{
    public float dmgPrecent;//伤害系数,物理伤害使用(如果固定伤害有值,也只使用固定伤害,不经过攻击力计算)
    public EDmgPropType dmgPropType; //伤害属性
    public int val; //固定伤害
    public float timeAtkStiff;//攻击硬直
    public int tenAtk;//韧性伤害
    public bool isIgnoreDef;//是否忽略防御
    public int resIgnore; //防御或抗性忽略
    public int roughnessIgnore; //强韧度忽略
    public bool isEnableCirt;//允许暴击
}

/// <summary>
/// 伤害结果
/// </summary>
public struct DmgResult
{
    public int dmg;
    public bool isCrit;

    /// <summary>
    /// 伤害属性
    /// </summary>
    public EDmgPropType eDmgPropType;
}

public struct HealResult
{
    public int heal;
}

public class Character : ITriggedable
{
    public RoleEntityCtl entityCtl;
    public RoleCfg roleData;
    public PropData propData;

    public List<Skill> lstSkill;
    public int teamLoc;
    public ECamp camp;

    private ECharacterState state;

    public float mTimeStiff;

    public float mTimePower;

    public Skill mSkillPowering;//正在蓄力的技能

    private bool _hasQuickSkill = false;

    public Character target;//仇恨目标

    public AI ai;

    public List<BuffBase> lstBuffs;

    /// <summary>
    /// 触发次数管理
    /// </summary>
    public SkillProcTimeMgr procTimeMgr;

    public ECharacterState State
    {
        get
        {
            return state;
        }

        set
        {
            Debug.Log($"{roleData.Tid},State=>{value}");//##########
            state = value;
        }
    }

    public Character(CharacterForRaid charaSource)
    {
        roleData = charaSource.tbRoleData;

        InitEntity(roleData);

        InitSkill(charaSource.GetSkillList());

        InitPropData(roleData, charaSource.propData);

        lstBuffs = new List<BuffBase>(10);

        procTimeMgr = new SkillProcTimeMgr();

        mTimeStiff = CalculateInitialStiffTime();

        State = ECharacterState.Stiff;
    }

    public Character(int dataID)
    {
        roleData = Tb.RoleCfgTable[dataID];

        InitEntity(roleData);

        InitSkill(roleData);

        InitPropData(roleData, null);

        lstBuffs = new List<BuffBase>(10);

        procTimeMgr = new SkillProcTimeMgr();

        //AI
        ai = new AI(this);

        mTimeStiff = CalculateInitialStiffTime();

        State = ECharacterState.Stiff;
    }

    /// <summary>
    /// 初始化属性数据
    /// </summary>
    private void InitPropData(RoleCfg roleCfg, PropData propDataSource)
    {
        propData = new PropData();
        propData.Init(roleCfg);
    }

    /// <summary>
    /// 计算初始硬直时间
    /// 公式：基础硬直(INITIAL_STIFF_COEFFICIENT/速度) - 反应/REACTION_COEFFICIENT，最低为INITIAL_STIFF_MIN秒
    /// </summary>
    private float CalculateInitialStiffTime()
    {
        float baseStiff = FightBalanceConfig.INITIAL_STIFF_COEFFICIENT / roleData.Speed;
        float reaction = propData.GetPropVal(EPropCode.REACTION);
        float finalStiff = baseStiff - reaction / FightBalanceConfig.REACTION_COEFFICIENT;
        return Mathf.Max(finalStiff, FightBalanceConfig.INITIAL_STIFF_MIN);
    }

    /// <summary>
    /// 使用静态角色数据初始化技能
    /// </summary>
    /// <param name="roleData"></param>
    private void InitSkill(RoleCfg roleData)
    {
        lstSkill = new List<Skill>(8);
        foreach (var skillID in roleData.Skills)
        {
            var skillData = SkillDataer.Inst.Get(skillID);
            lstSkill.Add(new Skill(this, skillData));
        }
    }

    private void InitSkill(List<SkillBaseData> lstSkill)
    {
        this.lstSkill = new List<Skill>(8);
        foreach (var skill in lstSkill)
        {
            if (skill != null)
            {
                this.lstSkill.Add(new Skill(this, skill));
            }
        }
    }

    public void InitEntity(RoleCfg roleData)
    {
        var go = GoPool.Inst.PopOrInst(roleData.Model, "Prefabs/Character");
        entityCtl = GameUtil.GetOrAdd<RoleEntityCtl>(go);
        entityCtl.Init(this);
        entityCtl.SetSprite("idle");
    }

    public void PlayAnim(string animName)
    {
        entityCtl.PlayAnim(animName);
    }

    /// <summary>
    /// 添加一个buff.如果已存在相同,且可以叠加,则叠加一层,并刷新持续时间
    /// </summary>
    /// <param name="buffID"></param>
    /// <param name="caster"></param>
    public void AddABuff(int buffID, float dur, Character caster)
    {
        var buff = GetBuff(buffID);
        if (buff != null)
        {
            if (buff.GetBuffData().maxLayer > 1)
            {
                //叠加
                buff.ChangeLayer(1);
            }
            //刷新时间
            buff.RestartDur();
        }
        else
        {
            //新增buff
            buff = BuffFactory.CreateABuff(buffID, dur, this, caster);
            lstBuffs.Add(buff);
            buff.OnAdd();
            UIFight.Inst.RefreshBuffUIOnAdd(this, buff);
        }
    }

    /// <summary>
    /// 移除一个buff
    /// </summary>
    /// <param name="buffID"></param>
    public void RemoveBuff(int buffID)
    {
        var buff = GetBuff(buffID);
        if (buff != null)
        {
            buff.SetLayer(0);
        }
    }

    public BuffBase GetBuff(int id)
    {
        foreach (var t in lstBuffs)
        {
            if (t.GetBuffData().ID == id && t.IsValid())
            {
                return t;
            }
        }
        return null;
    }

    /// <summary>
    /// 正常状态更新    
    /// </summary>
    public void UpdateInNormalStage()
    {
        if (!IsAlive())
        {
            //死亡
            entityCtl.SetPos(Vector3.right * 1000);
        }

        var oriTimeStiff = mTimeStiff;
        mTimeStiff -= Time.deltaTime;
        mTimeStiff = Mathf.Max(mTimeStiff, 0);

        if (State == ECharacterState.Power)
        {
            mTimePower += Time.deltaTime;
        }

        //更新buff
        RefreshBuff();

        if (IsEnableAction)
        {
            if (oriTimeStiff > 0 && mTimeStiff <= 0)
            {
                ActiveAction();
            }

            //等待恢复MP
            //if (State == ECharacterState.Wait)
            //{
            //    if (Time.frameCount % 60 == 0)
            //    {
            //        PlayerRolePropDataMgr.Inst.ChangeMP(5);
            //        FightState.Inst.fightViewBehav.CacheViewCmd(new FightViewCmdMPChange(0,PlayerRolePropDataMgr.Inst.propData.mp));
            //    }
            //}
        }

        //更新图片
        if (State == ECharacterState.Dying)
        {
            entityCtl.SetSprite("dying");
        }
        else if (State == ECharacterState.Def)
        {
            entityCtl.SetSprite("def");
        }
        else if (State == ECharacterState.Power)
        {
            entityCtl.SetSprite("power");
        }
        else
        {
            entityCtl.SetSprite("idle");
        }
    }

    internal void OnSkillProc(Skill skill)
    {
        Debug.Log("t>>OnSkillProc:" + skill.GetBaseData().name);
        //技能次数限制
        procTimeMgr.OnSkillProc(skill);
    }

    void RefreshBuff()
    {
        foreach (var buff in lstBuffs)
        {
            buff.UpdateDur(Time.deltaTime);
        }

        for (int i = lstBuffs.Count - 1; i >= 0; i--)
        {
            if (!lstBuffs[i].IsValid())
            {
                UIFight.Inst.RefreshBuffUIOnRemove(this, lstBuffs[i]);
                lstBuffs.RemoveAt(i);
            }
        }
    }

    /// <summary>
    /// 拥有行动能力,可以行动
    /// </summary>
    /// <returns></returns>
    public bool IsEnableAction
    {
        get
        {
            return State != ECharacterState.Dying && State != ECharacterState.Dead;
        }
    }

    /// <summary>
    /// 进入触发
    /// </summary>
    public void ActiveAction()
    {
        //State = ECharacterState.Active;
        //从break中恢复
        var buffBreak = GetBuff(2);
        if (buffBreak != null && buffBreak.IsValid())
        {
            buffBreak.SetLayer(0);
            RefreshBuff();
            propData.RecoverTenacity();
            UIHPRoot.Inst.RefreshTarget(this);
        }

        //进入触发
        FightState.Inst.SetActiveCharacte(this);
    }

    public bool IsInReady()
    {
        return mTimeStiff <= 0;
    }

    public void ActionSelectPoweringSkill(Character target)
    {
        OnActionSelected(mSkillPowering, target);
    }

    public void OnActionSelected(Skill skill, Character target)
    {
        //计算技能目标
        var targets = new List<Character>();
        var skillData = skill.GetBaseData();
        if (skillData.targetCount == 1)
        {
            targets.Add(target);
        }
        else if (skillData.targetCount > 1)
        {
            targets = FightState.Inst.characterMgr.GetCharactersOfCamp(GetEnemyCamp());
        }
        ActionContent content = FightActionFactory.Inst.CreateActionContent(this, skill, targets);
        FightState.Inst.CaheAction(FightActionFactory.Inst.CreateFightAction(skill, content));
        FightState.Inst.ToNextStage();
    }

    /// <summary>
    /// 清理角色实体
    /// </summary>
    internal void Clear()
    {
        entityCtl.Cache();
    }

    public bool HasQuickSkill()
    {
        return _hasQuickSkill;
    }

    public ECamp GetEnemyCamp()
    {
        switch (camp)
        {
            case ECamp.Ally:
                return ECamp.Enemy;
            case ECamp.Enemy:
                return ECamp.Ally;
            default:
                throw new ArgumentOutOfRangeException();
        }
    }

    internal HealResult HealTarget(Character target, float heal)
    {
        var val = CalHeal(heal);
        target.Healed(CalHeal(heal));
        //TODO 濒死治疗
        return new HealResult() { heal = val };
    }

    /// <summary>
    /// 受到伤害
    /// </summary>
    /// <param name="dmgData"></param>
    /// <returns></returns>
    public DmgResult HurtSelf(DmgData dmgData)
    {
        DmgResult dmgResult = new();
        //忽略防御状态
        dmgData.isIgnoreDef = true;
        if(dmgData.dmgPropType == EDmgPropType.Phy)
        {
            dmgResult = CalPhyDmgToTarget(dmgData, target);
        }else
        {
            dmgResult = CalElementDmgToTarget(dmgData, target);
        }

        //调试用。降低100倍伤害
        if (DebugCMD.isInvincible)
        {
            if (camp == ECamp.Enemy)
            {
                dmgResult.dmg = Mathf.FloorToInt(dmgResult.dmg * 0.01f);
            }
        }


        Hurted(dmgResult.dmg);

        return dmgResult;
    }

    public DmgResult DamageTarget(Character target, DmgData dmgData)
    {
        DmgResult dmgResult = new();
        if(dmgData.dmgPropType == EDmgPropType.Phy)
        {
            dmgResult = CalPhyDmgToTarget(dmgData, target);
        }else
        {
            dmgResult = CalElementDmgToTarget(dmgData, target);
        }

        //调试用。降低100倍伤害
        if (DebugCMD.isInvincible)
        {
            if (camp == ECamp.Enemy)
            {
                dmgResult.dmg = Mathf.FloorToInt(dmgResult.dmg * 0.01f);
            }
        }

        target.Hurted(dmgResult.dmg);

        // 生命汲取：造成物理伤害时恢复攻击方生命值
        if (dmgResult.eDmgPropType == EDmgPropType.Phy && dmgResult.dmg > 0)
        {
            int lifeSteal = propData.GetPropVal(EPropCode.LIFE_STEAL);
            if (lifeSteal > 0)
            {
                // 恢复值为向上取整(伤害 * 生命汲取 / 100)
                int healAmount = Mathf.CeilToInt(dmgResult.dmg * lifeSteal / 100f);
                if (healAmount > 0)
                {
                    int oriHP = propData.HP;
                    Healed(healAmount);
                    var healResult = new HealResult() { heal = healAmount };
                    FightState.Inst.eventRecorder.CacheEvent(new FightEventHPHeal(this, oriHP, propData.HP, healResult));
                }
            }
        }

        if (target.IsEnableAction)
        {
            //硬直处理
            target.mTimeStiff = Mathf.Max(dmgData.timeAtkStiff, target.mTimeStiff);
            //削韧硬直
            int oriTenacity = target.propData.GetPropVal(EPropCode.TENACITY);
            target.propData.Tenacity -=  CalTenacityDmg(dmgData, target.propData);
            if (oriTenacity > 0 && target.propData.GetPropVal(EPropCode.TENACITY) <= 0)
            {
                //韧性清空
                target.OnTenacityCleared();
            }
        }

        return dmgResult;
    }

    /// <summary>
    /// 计算元素伤害
    /// </summary>
    /// <param name="dmgData"></param>
    /// <param name="target"></param>
    /// <returns></returns>
    /// <exception cref="NotImplementedException"></exception>
    private DmgResult CalElementDmgToTarget(DmgData dmgData, Character target)
    {
        var dmgResult = new DmgResult();
        if (target.State == ECharacterState.Def && !dmgData.isIgnoreDef)
        {
            //防御状态,伤害为0
            dmgResult.dmg = 0;
            dmgResult.eDmgPropType = dmgData.dmgPropType;
            return dmgResult;
        }
        //元素伤害使用固定伤害,不计算攻击力
        //技能系数表示固定伤害
        int baseDmg = Mathf.CeilToInt(dmgData.val);
        //元素伤害无法暴击
        //计算抗性
        var resCode = GameUtil.GetResTypeCodeByDmgPropType(dmgData.dmgPropType);
        int targetRes = target.propData.GetPropVal(resCode);
        //抗性穿透
        var resCodeIgnore = GameUtil.GetResIgnoreTypeCodeByDmgPropType(dmgData.dmgPropType);
        targetRes -= propData.GetPropVal(resCodeIgnore);
        //降低伤害效果自带的抗性穿透
        targetRes -= dmgData.resIgnore;
        //抗性最低为0
        targetRes = Mathf.Max(targetRes, 0);
        dmgResult.dmg = Mathf.CeilToInt(baseDmg * (1 - targetRes / 100f));
        dmgResult.eDmgPropType = EDmgPropType.Phy;
        return dmgResult;
    }

    /// <summary>
    /// 计算物理伤害
    /// </summary>
    /// <param name="dmgData"></param>
    /// <param name="target"></param>
    /// <returns></returns>
    /// <exception cref="NotImplementedException"></exception>
    private DmgResult CalPhyDmgToTarget(DmgData dmgData, Character target)
    {
        var dmgResult = new DmgResult();
        if (target.State == ECharacterState.Def && !dmgData.isIgnoreDef)
        {
            //防御状态,伤害为0
            dmgResult.dmg = 0;
            dmgResult.eDmgPropType = EDmgPropType.Phy;
            return dmgResult;
        }
        //基础伤害=技能系数*攻击力
        int baseDmg = 0;
        if (dmgData.val > 0)
        {
            //使用固定伤害
            baseDmg = dmgData.val;
        }else{
            baseDmg = Mathf.CeilToInt(dmgData.dmgPrecent * propData.GetPropVal(EPropCode.ATK_PHY));
        }
        //计算暴击
        if (dmgData.isEnableCirt)
        {
            var critRate = propData.GetPropVal(EPropCode.CRIT_RATE) / 100f;
            if(GameUtil.IsHitOdds(critRate))
            {
                //暴击
                baseDmg = Mathf.CeilToInt(baseDmg * (1 + propData.GetPropVal(EPropCode.CRIT_DAMAGE) / 100f));
                dmgResult.isCrit = true;
            }
        }

        //计算抗性
        int targetDef = target.propData.GetPropVal(EPropCode.ARMOR);
        //护甲穿透
        targetDef -= propData.GetPropVal(EPropCode.ARMOR_PENETRATE);
        //伤害自带的护甲穿透
        targetDef -= dmgData.resIgnore;
        //护甲最低为0
        targetDef = Mathf.Max(targetDef, 0);
        dmgResult.dmg = Mathf.CeilToInt(baseDmg * (1 - targetDef * 6 / (100 + targetDef * 6)));
        dmgResult.eDmgPropType = EDmgPropType.Phy;
        return dmgResult;
    }

    /// <summary>
    /// 计算韧性伤害
    /// </summary>
    /// <param name="tenAtk"></param>
    /// <param name="propDataTarget"></param>
    /// <returns></returns>
    private int CalTenacityDmg(DmgData dmgData, PropData propDataTarget)
    {
        var thoughness = propDataTarget.GetPropVal(EPropCode.TOUGHNESS);
        //无视强韧度
        thoughness -= propData.GetPropVal(EPropCode.THUNDER_PENETRATE);
        //伤害忽略强韧度
        thoughness -= dmgData.roughnessIgnore;
        thoughness = Math.Max(thoughness, 0);
        return Mathf.CeilToInt(dmgData.tenAtk * (1 - thoughness / 100f));
    }

    /// <summary>
    /// 受伤
    /// </summary>
    /// <param name="dmg"></param>
    private void Hurted(int dmg)
    {
        propData.ModifyHP(-1 * dmg);
    }

    private void Healed(int heal)
    {
       propData.ModifyHP(heal);
    }

    /// <summary>
    /// 立即死亡
    /// </summary>
    public void Killed()
    {
        propData.HP = 0;
    }

    public void HandleHPState(ActionContent content)
    {
        //死亡处理
        if (propData.HP <= 0)
        {
            if (camp == ECamp.Ally)
            {
                if (State != ECharacterState.Dying && State != ECharacterState.Dead)
                {
                    //进入濒死
                    ToDying();
                }
                else if (State == ECharacterState.Dying)
                {
                    //完全死亡
                    OnDie(content);
                    ToDead();
                }
            }
            else if (camp == ECamp.Enemy)
            {
                if (State != ECharacterState.Dead)
                {
                    //死亡
                    OnDie(content);
                    ToDead();
                }
            }

        }
        //濒死恢复处理：满血时从濒死状态恢复
        else if (State == ECharacterState.Dying && propData.HP >= propData.GetPropVal(EPropCode.HP_MAX))
        {
            ToRecoverFromDying();
        }
    }

    /// <summary>
    /// 完全死亡
    /// </summary>
    private void ToDead()
    {
        UIFightLog.Inst.AppendLog($"<Color=red>{roleData.ShowName}死亡!</Color>");
        State = ECharacterState.Dead;
        //硬直清空
        mTimeStiff = 0f;
        mSkillPowering = null;
        mTimePower = 0f;
        //清空buff,所有buff层数归0
        ClearAllBuff();

        FightState.Inst.eventRecorder.CacheEvent(new FightEventDie(this));

        FightState.Inst.characterMgr.OnCharacterDead(this);

    }

    /// <summary>
    /// 清空所有buff
    /// </summary>
    private void ClearAllBuff()
    {
        foreach (var buff in lstBuffs)
        {
            buff.SetLayer(0);
        }
    }

    /// <summary>
    /// 濒死
    /// </summary>
    private void ToDying()
    {
        UIFightLog.Inst.AppendLog($"<Color=red>{roleData.ShowName}已经濒死!失去行动能力</Color>");
        State = ECharacterState.Dying;
        //硬直清空
        mTimeStiff = 0f;
        mTimePower = 0f;
        mSkillPowering = null;
        propData.HP = Mathf.CeilToInt(propData.GetPropVal(EPropCode.HP_MAX) * 0.5f);
        FightState.Inst.eventRecorder.CacheEvent(new FightEventToDying(this, propData.HP));
    }

    /// <summary>
    /// 从濒死状态恢复
    /// </summary>
    private void ToRecoverFromDying()
    {
        UIFightLog.Inst.AppendLog($"<Color=green>{roleData.ShowName}从濒死状态恢复!重新获得行动能力</Color>");
        State = ECharacterState.Wait;
        FightState.Inst.eventRecorder.CacheEvent(new FightEventRecoverFromDying(this, propData.HP));
    }

    /// <summary>
    /// 当韧性被清空
    /// </summary>
    private void OnTenacityCleared()
    {
        //中断蓄力
        State = ECharacterState.Stiff;
        mTimePower = 0f;
        mSkillPowering = null;
        //硬直时间
        mTimeStiff += roleData.TenClearStiff;

        //添加BREAK BUFF
        //TODO 韧性清空BREAK持续时间
        AddABuff(2, 0, null);
        //propData.RecoverTenacity();
        UIHPRoot.Inst.RefreshTarget(this);
    }

    private int CalDmg(float skillDmg)
    {
        return Mathf.CeilToInt(skillDmg * propData.GetPropVal(EPropCode.ATK_PHY));
    }

    int CalHeal(float skillDmg)
    {
        return Mathf.CeilToInt(skillDmg * propData.GetPropVal(EPropCode.ATK_PHY));
    }

    /// <summary>
    /// 濒死也算存活
    /// </summary>
    /// <returns></returns>
    internal bool IsAlive()
    {
        return State != ECharacterState.Dead;
    }

    /// <summary>
    /// 死亡时
    /// </summary>
    /// <param name="sourceContent"></param>
    public void OnDie(ActionContent sourceContent)
    {
        Debug.Log("t>>死亡触发" + this.roleData.ShowName);//##########
        foreach (var skill in lstSkill)
        {
            skill.OnDie(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnDie(sourceContent);
        }
    }

    /// <summary>
    /// 受击时
    /// </summary>
    /// <param name="sourceContent"></param>
    public void OnHitted(ActionContent sourceContent)
    {
        foreach (var skill in lstSkill)
        {
            skill.OnHitted(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnHitted(sourceContent);
        }
    }

    /// <summary>
    /// 受伤时
    /// </summary>
    /// <param name="sourceContent"></param>
    public void OnHurtd(ActionContent sourceContent)
    {
        Debug.Log("t>>受伤触发" + this.roleData.ShowName);//##########
        foreach (var skill in lstSkill)
        {
            skill.OnHurtd(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnHurtd(sourceContent);
        }
    }

    /// <summary>
    /// 攻击宣言时
    /// </summary>
    /// <param name="sourceContent"></param>
    public void OnStartAttack(ActionContent sourceContent)
    {
        foreach (var skill in lstSkill)
        {
            skill.OnStartAttack(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnStartAttack(sourceContent);
        }
    }

    public void OnStartAttacked(ActionContent sourceContent)
    {
        foreach (var skill in lstSkill)
        {
            skill.OnStartAttacked(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnStartAttacked(sourceContent);
        }
    }

    internal List<FightSkillProcessorBase> GetProcOfPassiveTried(string tri, ActionContent content)
    {
        List<FightSkillProcessorBase> lst = new List<FightSkillProcessorBase>();
        foreach (var skill in lstSkill)
        {
            var lstProc = skill.GetPros();
            foreach (var proc in lstProc)
            {
                if (proc.IsTried(tri))
                {
                    lst.Add(proc);
                }
            }
        }
        foreach (var buff in lstBuffs)
        {
            var lstProc = buff.GetProcs();
            foreach (var proc in lstProc)
            {
                if (proc.IsTried(tri))
                {
                    lst.Add(proc);
                }
            }
        }
        return lst;
    }

    /// <summary>
    /// 回合结束前
    /// </summary>
    /// <param name="sourceContent"></param>
    public void OnBeforeEndTurn(ActionContent sourceContent)
    {
        foreach (var skill in lstSkill)
        {
            skill.OnBeforeEndTurn(sourceContent);
        }
        foreach (var buff in lstBuffs)
        {
            buff.OnBeforeEndTurn(sourceContent);
        }
    }
}