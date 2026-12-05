unit Atlas.IDE.Analysis.Architecture.Providers.Protocol;

// IAtlasArchitectureProtocol (#3093) über TAtlasArchitectureAnswer und TAtlasArchitectureCommands: So baut das
// Fenster „Atlas-Architektur“ Argumente und liest Antworten, ohne die Logik selbst einzubinden. Erzeugt von der
// Shell.

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
  TAtlasArchitectureProtocol = class(TInterfacedObject, IAtlasArchitectureProtocol)
  public
    function Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel; out AEnabled: Boolean): Boolean;
    function Arguments(const AProjectUri: string; const AOptions: TAtlasArchitectureOptions): string;
    function SaveArguments(const AProjectUri, AFileName: string; const AOptions: TAtlasArchitectureOptions): string;
    function SavedFile(const AAnswer: string): string;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Model,
  Atlas.IDE.Analysis.Architecture.Commands;

{ TAtlasArchitectureProtocol }

function TAtlasArchitectureProtocol.Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel;
  out AEnabled: Boolean): Boolean;
begin
  Result := TAtlasArchitectureAnswer.Parse(AAnswer, AModel, AEnabled);
end;

function TAtlasArchitectureProtocol.Arguments(const AProjectUri: string;
  const AOptions: TAtlasArchitectureOptions): string;
begin
  Result := TAtlasArchitectureCommands.Arguments(AProjectUri, AOptions);
end;

function TAtlasArchitectureProtocol.SaveArguments(const AProjectUri, AFileName: string;
  const AOptions: TAtlasArchitectureOptions): string;
begin
  Result := TAtlasArchitectureCommands.SaveArguments(AProjectUri, AFileName, AOptions);
end;

function TAtlasArchitectureProtocol.SavedFile(const AAnswer: string): string;
begin
  Result := TAtlasArchitectureCommands.SavedFile(AAnswer);
end;

end.
