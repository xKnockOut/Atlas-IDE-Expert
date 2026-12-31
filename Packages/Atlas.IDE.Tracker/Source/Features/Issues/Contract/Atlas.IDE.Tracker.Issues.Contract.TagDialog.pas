/// <summary>Dialog „Tag setzen“ für die Steuerung, ohne VCL (#3803).</summary>
/// <remarks>
/// In der IDE liefert ihn das Hosting (Atlas.IDE.Tracker.Issues.Hosting.TagDialog), ohne Fenster ist er still. Der
/// Dialog steht sofort; die Tags holt der Aufrufer im Hintergrund und reicht sie über IAtlasTagDialog nach.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.TagDialog;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Der offene Dialog; nach dem Schließen wirkungslos. Nur im Hauptthread.</summary>
  IAtlasTagDialog = interface
    ['{0E2B7E0C-6B0A-4D2C-9A54-6F0C1B7D9E21}']
    /// <summary>Tags zur Auswahl; die schon gesetzten lässt der Dialog weg.</summary>
    procedure ShowTags(const ATags: TArray<TAtlasIssueTag>);
    /// <summary>Grund AText statt der Liste.</summary>
    procedure ShowError(const AText: string);
  end;

  /// <summary>Womit der Dialog beginnt.</summary>
  TAtlasTagAsk = record
    /// <summary>Kennung des Issues für den Titel.</summary>
    Key: string;
    /// <summary>Am Issue gesetzte Tags.</summary>
    Present: TArray<TAtlasIssueTag>;
    /// <summary>Beginnt das Laden der Auswahl; gerufen, sobald es den Dialog gibt.</summary>
    Load: TProc<IAtlasTagDialog>;
  end;

  /// <summary>Dialog „Tag setzen“; ohne Fenster die stille Fassung (abgebrochen).</summary>
  IAtlasTagDialogs = interface
    ['{B3D1F6A4-58C7-4E0E-8C39-2A9E4D7F1B60}']
    /// <summary>Dialog modal zeigen; True mit dem gewählten Tag.</summary>
    function Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
  end;

implementation

end.
