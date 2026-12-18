using System;
using Project;
using Table.Data;
using UniCore;

namespace ScriptsC_
{
    public class Test : UnityEngine.MonoBehaviour
    {
        private void Start()
        {
            new TableCache().Init();
            new TableIdxCache().Init();
            UnityEngine.Debug.Log(Tb.CFightCampTable[Tb.CFightCampCode.ALLY].Val);
        }
    }
}