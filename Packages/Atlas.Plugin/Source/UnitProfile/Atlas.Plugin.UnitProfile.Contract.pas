/// <summary>Daten des Reiters „Atlas“ unter dem Editor (#2654): Abschnitte mit Titel, Zusammenfassung, Zeilen und
/// Knopf, ohne VCL und OTA.</summary>
/// <remarks>
/// Reiter „Atlas“ unter dem Editor mit dem Steckbrief einer Unit (#2654), Daten ohne VCL und OTA: ein Abschnitt
/// (Befunde, Metriken, Tests, Abhängigkeiten, Doku, Kopf) liefert einen Block aus Titel, Zusammenfassung, Zeilen und
/// optional einem Knopf. Der Vertrag zwischen Modulen (Atlas.IDE.Base.Foundation.UnitProfile) nennt diese Typen als
/// Alias; mit ihnen rechnet Atlas.Plugin.UnitProfile.Layout, das keine Foundation sieht.
/// </remarks>
unit Atlas.Plugin.UnitProfile.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Zeichen vor einer Zeile; bestimmt auch die Sortierung (Fehler zuerst).</summary>
  TAtlasUnitProfileMark = (None, Error, Warning, Hint, Info, Passed, Failed, Cycle);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile eines Abschnitts; Doppelklick springt nach FileName, Line, Character.</summary>
  TAtlasUnitProfileItem = record
    Text: string;
    /// <summary>Zweite Spalte (Zeile, Ergebnis, Anzahl); '' = leer.</summary>
    Detail: string;
    Mark: TAtlasUnitProfileMark;
    /// <summary>Ziel des Sprungs; '' = die Unit des Reiters.</summary>
    FileName: string;
    /// <summary>Zeile des Sprungs, 0-basiert; -1 = kein Sprung.</summary>
    Line: Integer;
    /// <summary>Spalte des Sprungs, 0-basiert.</summary>
    Character: Integer;
    /// <summary>Zeile mit Text, Detail, Markierung und Sprungziel.</summary>
    class function Create(const AText, ADetail: string; AMark: TAtlasUnitProfileMark; const AFileName: string;
      ALine, ACharacter: Integer): TAtlasUnitProfileItem; static;
  end;

  TAtlasUnitProfileItems = TArray<TAtlasUnitProfileItem>;

  /// <summary>Inhalt eines Abschnitts für eine Unit.</summary>
  TAtlasUnitProfileBlock = record
    /// <summary>Überschrift mit Anzahl, z. B. „Befunde (3)“.</summary>
    Title: string;
    /// <summary>Text unter der Überschrift (Kopfzeile, Zähler, XMLDoc); Zeilen mit #13#10 getrennt; '' = keiner.
    /// </summary>
    Summary: string;
    Items: TAtlasUnitProfileItems;
    /// <summary>Beschriftung des Knopfs („Ausführen“, „In Atlas-Doku öffnen“); '' = kein Knopf.</summary>
    ActionCaption: string;
    /// <summary>Der Abschnitt hat nichts zu dieser Unit (wird ausgelassen).</summary>
    Empty: Boolean;
  end;

  /// <summary>Kennung und Vorgabe-Reihenfolge eines Abschnitts.</summary>
  TAtlasUnitProfileSectionInfo = record
    /// <summary>head, findings, metrics, tests, dependencies, docs (steht in editor.unitTab.sections).</summary>
    Id: string;
    /// <summary>Kleiner weiter oben bzw. links.</summary>
    Order: Integer;
    /// <summary>Abschnitt AId mit Vorgabe-Reihenfolge AOrder.</summary>
    class function Create(const AId: string; AOrder: Integer): TAtlasUnitProfileSectionInfo; static;
  end;

  TAtlasUnitProfileSectionInfos = TArray<TAtlasUnitProfileSectionInfo>;

implementation

{ TAtlasUnitProfileItem }

class function TAtlasUnitProfileItem.Create(const AText, ADetail: string; AMark: TAtlasUnitProfileMark;
  const AFileName: string; ALine, ACharacter: Integer): TAtlasUnitProfileItem;
begin
  Result.Text := AText;
  Result.Detail := ADetail;
  Result.Mark := AMark;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

{ TAtlasUnitProfileSectionInfo }

class function TAtlasUnitProfileSectionInfo.Create(const AId: string; AOrder: Integer): TAtlasUnitProfileSectionInfo;
begin
  Result.Id := AId;
  Result.Order := AOrder;
end;

end.
