/// <summary>IAtlasArchitectureProtocol über TAtlasArchitectureAnswer und TAtlasArchitectureCommands, erzeugt von der
/// Shell.</summary>
/// <remarks>
/// IAtlasArchitectureProtocol (#3093) über TAtlasArchitectureAnswer und TAtlasArchitectureCommands: So baut das
/// Fenster „Atlas-Architektur“ Argumente und liest Antworten, ohne die Logik selbst einzubinden. Erzeugt von der
/// Shell.</remarks>
unit Atlas.IDE.Analysis.Architecture.Providers.Protocol;

interface

uses
  Atlas.IDE.Analysis.Architecture.Contract;

type
  TAtlasArchitectureProtocol = class(TInterfacedObject, IAtlasArchitectureProtocol)
  public
    /// <summary>Liest die Antwort von atlas.architecture (TAtlasArchitectureAnswer.Parse); AEnabled False bei
    /// ausgeschalteter Funktion.</summary>
    function Parse(const AAnswer: string; out AModel: TAtlasArchitectureModel; out AEnabled: Boolean): Boolean;
    /// <summary>Argumente für atlas.architecture zum Projekt AProjectUri mit den Optionen AOptions.</summary>
    function Arguments(const AProjectUri: string; const AOptions: TAtlasArchitectureOptions): string;
    /// <summary>Argumente für atlas.architecture.saveReport: Bericht bzw. Stand in die Datei AFileName
    /// schreiben.</summary>
    function SaveArguments(const AProjectUri, AFileName: string; const AOptions: TAtlasArchitectureOptions): string;
    /// <summary>Datei, die der Server laut Antwort von atlas.architecture.saveReport geschrieben hat; '' ohne
    /// Angabe.</summary>
    function SavedFile(const AAnswer: string): string;
  end;

implementation

uses
  Atlas.IDE.Analysis.Architecture.Internals.Model,
  Atlas.IDE.Analysis.Architecture.Internals.Commands;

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
