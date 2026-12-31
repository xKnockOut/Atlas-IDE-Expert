/// <summary>Zeilen der Gliederung ohne eigenen Knoten: Beschreibung und Darstellung.</summary>
/// <remarks>
/// Eine Zeile der Art Extra zeigt über ihr Feld Extra auf eine dieser Beschreibungen. Die geerbten Mitglieder (#2581)
/// und der Hinweis „Zeilen gelöscht“ (#2576) füllen dieselbe Liste.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.ExtraRows;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Group: „geerbt von …“; Member: geerbtes Mitglied; Open: abstrakt und nicht überschrieben;
  /// Overridden: hier überschrieben; Missing: Vorfahr nicht gefunden; Deleted: „Zeilen gelöscht“ (#2576).</summary>
  TAtlasOutlineExtraStyle = (Group, Member, Open, Overridden, Missing, Deleted);
{$SCOPEDENUMS OFF}

  /// <summary>Beschreibung einer Zeile ohne eigenen Knoten (Art Extra).</summary>
  TAtlasOutlineExtraRow = record
    Style: TAtlasOutlineExtraStyle;
    /// <summary>Hauptteil: Zeichen der Sichtbarkeit und Name bzw. Kopfzeile.</summary>
    Text: string;
    /// <summary>Gedämpft dahinter (Unit, „überschrieben“ …).</summary>
    Detail: string;
    /// <summary>Schlüssel zum Auf- und Zuklappen; leer bei Zeilen ohne Kinder.</summary>
    Path: string;
    /// <summary>Ohne Eingriff zugeklappt (Vorfahren aus Bibliotheken).</summary>
    StartsCollapsed: Boolean;
    /// <summary>Deklaration im Vorfahr; FileName leer ohne Ziel.</summary>
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Für „Überschreiben“: Kopf und Sichtbarkeit im Vorfahr.</summary>
    Signature: string;
    Visibility: string;
    /// <summary>Typ der Gliederung, unter dem die Zeile steht.</summary>
    TypeNode: Integer;
  end;

  /// <summary>Beschreibungen aller Zeilen ohne Knoten; TAtlasOutlineRow.Extra ist der Index.</summary>
  TAtlasOutlineExtraRows = TArray<TAtlasOutlineExtraRow>;

implementation

end.
