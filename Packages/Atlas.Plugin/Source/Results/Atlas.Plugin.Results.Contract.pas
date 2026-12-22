/// <summary>Listen mit Kennungen im Ergebnisfenster als Daten: Einträge, Gruppen und Aktionen; nur Typen.</summary>
/// <remarks>
/// Listen mit Kennungen im Ergebnisfenster (#1455, #3093) als Daten: Einträge mit Kennung und Ort, Gruppen und die
/// Liste samt Aktionen. Base zeigt sie (IAtlasResultsItems aus Atlas.IDE.Base.Foundation.Results); die Ansicht
/// des Ergebnisfensters braucht dieselben Werte ohne Base-Vertrag. Nur Typen, kein Code.
/// </remarks>
unit Atlas.Plugin.Results.Contract;

interface

type
  /// <summary>Eintrag einer Liste mit Kennung (etwa eine Notiz, #545) bearbeiten bzw. löschen.</summary>
  TAtlasResultsItemAction = reference to procedure(const AItemId: string);

  /// <summary>Weiterer Eintrag im Kontextmenü eines Eintrags; Run bekommt dessen Kennung.</summary>
  TAtlasResultsItemCommand = record
    /// <summary>Beschriftung im Kontextmenü.</summary>
    Caption: string;
    /// <summary>Aktion; bekommt die Kennung des gewählten Eintrags.</summary>
    Run: TAtlasResultsItemAction;
    /// <summary>Eintrag mit Beschriftung ACaption und Aktion ARun.</summary>
    class function Make(const ACaption: string; const ARun: TAtlasResultsItemAction): TAtlasResultsItemCommand; static;
  end;

  /// <summary>Weitere Einträge des Kontextmenüs für den Eintrag AItemId; gefragt bei jedem Öffnen des Menüs.
  /// </summary>
  TAtlasResultsItemMenu = reference to function(const AItemId: string): TArray<TAtlasResultsItemCommand>;

  /// <summary>Eintrag einer Liste mit Kennung: Text, Ort für den Sprung (Line 0-basiert).</summary>
  TAtlasResultsItem = record
    Id: string;
    Caption: string;
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Gruppe einer Liste mit Kennungen (etwa die Notizen einer Datei).</summary>
  TAtlasResultsItemGroup = record
    Caption: string;
    FileName: string;
    Items: TArray<TAtlasResultsItem>;
  end;

  /// <summary>Liste mit Kennungen, die ein Modul zeigt (#1455; zuerst die Notizen, #545). Owner nennt den
  /// Besitzer („notes“); EditCaption bzw. DeleteCaption '' lassen den Eintrag im Kontextmenü weg. Entf löscht,
  /// solange OnDelete gesetzt ist.</summary>
  TAtlasResultsItemList = record
    Owner: string;
    Title: string;
    Groups: TArray<TAtlasResultsItemGroup>;
    /// <summary>Diesen Eintrag wählen; '' = den ersten.</summary>
    SelectId: string;
    EditCaption: string;
    DeleteCaption: string;
    OnEdit: TAtlasResultsItemAction;
    OnDelete: TAtlasResultsItemAction;
    /// <summary>Doppelklick bzw. Enter auf einem Eintrag statt des Sprungs zu FileName und Line (etwa eine
    /// Komponente im Designer wählen, #524); nil = Sprung.</summary>
    OnOpen: TAtlasResultsItemAction;
    /// <summary>Weitere Einträge des Kontextmenüs zwischen Bearbeiten und Löschen (etwa verwaiste Notiz neu anheften,
    /// #3334); nil = keine.</summary>
    Menu: TAtlasResultsItemMenu;
  end;

implementation

{ TAtlasResultsItemCommand }

class function TAtlasResultsItemCommand.Make(const ACaption: string;
  const ARun: TAtlasResultsItemAction): TAtlasResultsItemCommand;
begin
  Result.Caption := ACaption;
  Result.Run := ARun;
end;

end.
