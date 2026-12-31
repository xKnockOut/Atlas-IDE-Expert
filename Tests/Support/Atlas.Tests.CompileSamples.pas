unit Atlas.Tests.CompileSamples;

// Musterprojekte und Meldungen des Compilers für Tests der Teilnehmer am Build.

interface

uses
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Musterprojekte und Meldungen des Compilers.</summary>
  TCompileSamples = record
  public
    /// <summary>Make von P.dproj durch den Benutzer, Debug und Win32.</summary>
    class function UserMake: TAtlasCompileProject; static;
    /// <summary>AProject als Hintergrundlauf.</summary>
    class function InBackground(const AProject: TAtlasCompileProject): TAtlasCompileProject; static;
    /// <summary>AProject als Auftrag von „mcp“.</summary>
    class function Requested(const AProject: TAtlasCompileProject): TAtlasCompileProject; static;
    /// <summary>AProject als Syntaxprüfung.</summary>
    class function SyntaxCheck(const AProject: TAtlasCompileProject): TAtlasCompileProject; static;
    /// <summary>Ein Fehler in AFile und eine Warnung in Other.pas.</summary>
    class function Failure(const AFile: string): TArray<TAtlasCompilerMessage>; static;
  end;

implementation

{ TCompileSamples }

class function TCompileSamples.UserMake: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\P.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Kind := TAtlasCompileKind.Make;
end;

class function TCompileSamples.InBackground(const AProject: TAtlasCompileProject): TAtlasCompileProject;
begin
  Result := AProject;
  Result.Background := True;
end;

class function TCompileSamples.Requested(const AProject: TAtlasCompileProject): TAtlasCompileProject;
begin
  Result := AProject;
  Result.RequestedBy := 'mcp';
end;

class function TCompileSamples.SyntaxCheck(const AProject: TAtlasCompileProject): TAtlasCompileProject;
begin
  Result := AProject;
  Result.Kind := TAtlasCompileKind.Check;
end;

class function TCompileSamples.Failure(const AFile: string): TArray<TAtlasCompilerMessage>;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := Default(TAtlasCompilerMessage);
  Result[0].FileName := AFile;
  Result[0].Severity := TAtlasCompilerSeverity.Error;
  Result[1] := Default(TAtlasCompilerMessage);
  Result[1].FileName := 'C:\P\Other.pas';
  Result[1].Severity := TAtlasCompilerSeverity.Warning;
end;

end.
