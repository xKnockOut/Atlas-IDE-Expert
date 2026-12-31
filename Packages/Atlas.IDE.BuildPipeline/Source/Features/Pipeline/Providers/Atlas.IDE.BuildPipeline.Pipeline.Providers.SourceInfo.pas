/// <summary>Datei und Text der Include-Datei mit dem Quelltextstand (#2628) für den Befehl der Shell.</summary>
/// <remarks>Dieselbe Datei, die der Teilnehmer vor dem Bauen schreibt
/// (Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfo;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

type
  /// <summary>Setzt IAtlasSourceInfoFile mit den Entscheidungen des Features um.</summary>
  TAtlasSourceInfoFile = class(TInterfacedObject, IAtlasSourceInfoFile)
  public
    /// <summary>Pfad der Datei: ASetting (relativ zum Ordner des Projekts oder vollständig), leer = Vorgabe.
    /// </summary>
    function FileNameFor(const AProject, ASetting: string): string;
    /// <summary>Inhalt der Include-Datei für AValues.</summary>
    function Text(const AValues: TAtlasSourceInfoValues): string;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo;

{ TAtlasSourceInfoFile }

function TAtlasSourceInfoFile.FileNameFor(const AProject, ASetting: string): string;
begin
  Result := TAtlasSourceInfo.FileNameFor(AProject, ASetting);
end;

function TAtlasSourceInfoFile.Text(const AValues: TAtlasSourceInfoValues): string;
begin
  Result := TAtlasSourceInfo.Text(AValues);
end;


end.
