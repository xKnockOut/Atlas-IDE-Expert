/// <summary>IAtlasHotspotsProtocol über TAtlasHotspotCommands und TAtlasHotspotAnswer, erzeugt von der Shell.</summary>
/// <remarks>
/// IAtlasHotspotsProtocol (#3093) über TAtlasHotspotCommands und TAtlasHotspotAnswer: So baut das Fenster
/// „Atlas-Hotspots“ Argumente und liest Antworten, ohne die Logik selbst einzubinden. Erzeugt von der Shell.</remarks>
unit Atlas.IDE.Analysis.Hotspots.Providers.Protocol;

interface

uses
  Atlas.IDE.Analysis.Hotspots.Contract;

type
  TAtlasHotspotsProtocol = class(TInterfacedObject, IAtlasHotspotsProtocol)
  public
    /// <summary>Argumente für atlas.hotspots zum Projekt AProjectUri auf der Ebene ALevel; ARefresh rechnet
    /// neu.</summary>
    function Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string;
    /// <summary>Argumente für atlas.hotspots.saveReport: Bericht in die Datei AFileName schreiben.</summary>
    function SaveArguments(const AProjectUri, AFileName, ALevel: string): string;
    /// <summary>Datei, die der Server laut Antwort von atlas.hotspots.saveReport geschrieben hat; '' ohne
    /// Angabe.</summary>
    function SavedFile(const AAnswer: string): string;
    /// <summary>True, wenn der Server noch rechnet ("pending").</summary>
    function IsPending(const AAnswer: string): Boolean;
    /// <summary>Lage (Zeile und Spalte ab 0) des Symbols einer Tabellenzeile in ALines: der Name AMethod in der Zeile
    /// ALine; ohne AMethod der letzte Teil des Unit-Namens in der unit-Zeile. False, wenn er fehlt.</summary>
    function SymbolPlace(const ALines: TArray<string>; ALine: Integer; const AMethod: string;
      out AFoundLine, AColumn: Integer): Boolean;
    /// <summary>Liest die Antwort von atlas.hotspots samt ausgeschaltet, ohne Versionsverwaltung und Meldung.</summary>
    function Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled, AHasVcs: Boolean;
      out AMessage: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Analysis.Hotspots.Internals.Model;

{ TAtlasHotspotsProtocol }

function TAtlasHotspotsProtocol.Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string;
begin
  Result := TAtlasHotspotCommands.Arguments(AProjectUri, ALevel, ARefresh);
end;

function TAtlasHotspotsProtocol.SaveArguments(const AProjectUri, AFileName, ALevel: string): string;
begin
  Result := TAtlasHotspotCommands.SaveArguments(AProjectUri, AFileName, ALevel);
end;

function TAtlasHotspotsProtocol.SavedFile(const AAnswer: string): string;
begin
  Result := TAtlasHotspotCommands.SavedFile(AAnswer);
end;

function TAtlasHotspotsProtocol.IsPending(const AAnswer: string): Boolean;
begin
  Result := TAtlasHotspotCommands.IsPending(AAnswer);
end;

function TAtlasHotspotsProtocol.SymbolPlace(const ALines: TArray<string>; ALine: Integer; const AMethod: string;
  out AFoundLine, AColumn: Integer): Boolean;
begin
  Result := TAtlasHotspotCommands.SymbolPlace(ALines, ALine, AMethod, AFoundLine, AColumn);
end;

function TAtlasHotspotsProtocol.Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled,
  AHasVcs: Boolean; out AMessage: string): Boolean;
begin
  Result := TAtlasHotspotAnswer.Parse(AAnswer, AModel, AEnabled, AHasVcs, AMessage);
end;

end.
