namespace Torvin.Model.Enums;

// Potrošnja u odnosu na mjesečni limit: Near od praga (BudgetMath.NearPercent) do limita, Over preko limita
public enum BudgetState
{
    Ok = 1,
    Near = 2,
    Over = 3,
}
