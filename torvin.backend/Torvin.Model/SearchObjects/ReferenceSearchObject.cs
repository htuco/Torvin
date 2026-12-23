namespace Torvin.Model.SearchObjects;

// Šifarnici koje administrator uređuje. Padajuće liste čitaju stalan redoslijed, a ekran za uređivanje traži najnovije
// prve, da se nov zapis odmah vidi na vrhu
public class ReferenceSearchObject : BaseSearchObject
{
    public bool NewestFirst { get; set; }
}
