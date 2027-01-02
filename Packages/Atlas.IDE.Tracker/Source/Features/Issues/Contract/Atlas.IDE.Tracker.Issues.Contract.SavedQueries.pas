/// <summary>Vertrag der im Tracker gespeicherten Suchen (#2439).</summary>
/// <remarks>
/// YouTrack kennt gespeicherte Suchen, eigene und geteilte. „Meine Issues“
/// zeigt sie in der Klappliste neben den Abfragen aus den Einstellungen; sie
/// werden nur gelesen, nie geändert. Ein Anbieter ohne gespeicherte Suchen
/// (GitHub) setzt IAtlasTrackerSavedQueries nicht um.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SavedQueries;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Eine im Tracker gespeicherte Suche.</summary>
  TAtlasSavedQuery = record
    /// <summary>Kennung im Tracker; bleibt beim Umbenennen gleich.</summary>
    Id: string;
    /// <summary>Name, wie ihn der Tracker zeigt.</summary>
    Name: string;
    /// <summary>Suchtext in der Sprache des Trackers.</summary>
    Query: string;
    /// <summary>Anmeldename des Besitzers; '' unbekannt.</summary>
    Owner: string;
    /// <summary>Gehört dem angemeldeten Benutzer; sonst ist sie geteilt.</summary>
    Mine: Boolean;
    /// <summary>Suche mit allen Angaben; Name und Suchtext ohne Leerraum am Rand.</summary>
    class function Create(const AId, AName, AQuery, AOwner: string; AMine: Boolean): TAtlasSavedQuery; static;
  end;

  /// <summary>Gespeicherte Suchen lesen (optional, über Supports am Anbieter).</summary>
  IAtlasTrackerSavedQueries = interface
    ['{B1D3F6A2-5C48-4E97-8F20-3A6D9C7E1B54}']
    /// <summary>Alle Suchen, die der angemeldete Benutzer sieht, die eigenen zuerst, je nach Name geordnet.
    /// True mit einem anderen AError als None: Die Suchen sind gelesen, aber wem sie gehören, blieb offen; Mine ist
    /// dann überall False. Läuft im Hintergrund.</summary>
    function SavedQueries(const ACall: TAtlasTrackerCall; out AQueries: TArray<TAtlasSavedQuery>;
      out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasSavedQuery }

class function TAtlasSavedQuery.Create(const AId, AName, AQuery, AOwner: string; AMine: Boolean): TAtlasSavedQuery;
begin
  Result.Id := AId;
  Result.Name := Trim(AName);
  Result.Query := Trim(AQuery);
  Result.Owner := AOwner;
  Result.Mine := AMine;
end;

end.
