/// <summary>Vertrag zur Galerie der IDE: Assistenten der Kategorie „Atlas“ und ihr Anmelden.</summary>
/// <remarks>
/// Kategorie „Atlas“ in Datei › Neu › Weitere (#1821). Welche Assistenten gelten, entscheidet
/// Atlas.IDE.Base.Core.Generate.Gallery; in der IDE meldet sie Atlas.IDE.Base.Adapters.GalleryWizards an.</remarks>
unit Atlas.IDE.Base.Foundation.Gallery;

interface

uses
  System.SysUtils;

type
  /// <summary>Ein Assistent der Galerie: Befehl, Name und Beschreibung.</summary>
  TAtlasGalleryItem = record
    CommandId: string;
    Caption: string;
    Comment: string;
  end;

  /// <summary>Zugang zur Galerie der IDE.</summary>
  IAtlasGalleryIde = interface
    ['{5F0C7E5B-8D0A-4B0F-9C43-1E6A5B7D2F18}']
    /// <summary>Assistenten AItems in der Kategorie „Atlas“ anmelden (Kategorie bei Bedarf anlegen); ARun führt den
    /// Befehl eines Assistenten über seine Id aus. Liefert die Zahl der angemeldeten Assistenten.</summary>
    function Add(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
    /// <summary>Alle angemeldeten Assistenten abmelden.</summary>
    procedure RemoveWizards;
    /// <summary>Kategorie „Atlas“ löschen.</summary>
    procedure DeleteCategory;
  end;

implementation

end.
