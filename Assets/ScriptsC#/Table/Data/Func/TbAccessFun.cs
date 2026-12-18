using System;

namespace Table.Data
{
	public partial class Tb
	{
		private static Action _cbTableInit = null;
		private static Func<int, NoReturnFun> _noReturnCB = null;
		private static Func<int, ReturnFun> _returnFun = null;



		public delegate void NoReturnFun(params object[] arg);
		public delegate object ReturnFun(params object[] arg);

		public delegate object Rf(params object[] arg);

		// 设置初始化委托， 设置访问函数
		public static  void SetInitFun(Action c,
										Func<int, NoReturnFun> noRet,
										Func<int, ReturnFun> ret)
		{
			_cbTableInit = c;
			_noReturnCB = noRet;
			_returnFun = ret;
		}

		// 初始化表格函数接口
		public static  void InitTableFun()
		{
			_cbTableInit?.Invoke();
		}


		// 传入id
		public NoReturnFun GetNoReturnFun(int id)
		{
			return _noReturnCB(id);
		}

		public ReturnFun GetReturnFun(int id)
		{
			return _returnFun(id);
		}
	}


}

