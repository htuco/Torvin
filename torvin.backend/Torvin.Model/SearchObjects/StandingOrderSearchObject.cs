using System.ComponentModel.DataAnnotations;
using Torvin.Model.Enums;

namespace Torvin.Model.SearchObjects;

// Fts traži po imenu primaoca i napomeni
public class StandingOrderSearchObject : BaseSearchObject
{
    [EnumDataType(typeof(StandingOrderStatus), ErrorMessage = "Nepoznat status naloga.")]
    public StandingOrderStatus? Status { get; set; }

    [EnumDataType(typeof(StandingOrderFrequency), ErrorMessage = "Nepoznata učestalost naloga.")]
    public StandingOrderFrequency? Frequency { get; set; }
}
