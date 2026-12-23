using System.ComponentModel.DataAnnotations;

namespace Torvin.Model.Requests;

public class AssistantQuestionRequest
{
    public const int MaxLength = 500;

    [Required(ErrorMessage = "Unesite pitanje.")]
    [MaxLength(MaxLength, ErrorMessage = "Pitanje može imati najviše 500 znakova.")]
    public string Question { get; set; } = "";
}
