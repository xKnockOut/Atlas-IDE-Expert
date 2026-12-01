unit Atlas.IDE.Analysis.Hotspots.Providers.Protocol;

// IAtlasHotspotsProtocol (#3093) über TAtlasHotspotCommands und TAtlasHotspotAnswer: So baut das Fenster
// „Atlas-Hotspots“ Argumente und liest Antworten, ohne die Logik selbst einzubinden. Erzeugt von der Shell.

interface

uses
  Atlas.IDE.Analysis.Hotspots.Contract;

type
  TAtlasHotspotsProtocol = class(TInterfacedObject, IAtlasHotspotsProtocol)
  public
    function Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string;
    function SaveArguments(const AProjectUri, AFileName, ALevel: string): string;
    function SavedFile(const AAnswer: string): string;
    function IsPending(const AAnswer: string): Boolean;
    function NameColumn(const ALineText, AName: string): Integer;
    function Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled, AHasVcs: Boolean;
      out AMessage: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.Analysis.Hotspots.Model;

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

function TAtlasHotspotsProtocol.NameColumn(const ALineText, AName: string): Integer;
begin
  Result := TAtlasHotspotCommands.NameColumn(ALineText, AName);
end;

function TAtlasHotspotsProtocol.Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled,
  AHasVcs: Boolean; out AMessage: string): Boolean;
begin
  Result := TAtlasHotspotAnswer.Parse(AAnswer, AModel, AEnabled, AHasVcs, AMessage);
end;

end.
