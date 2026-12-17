/// <summary>Verträge und Beiträge der Build-Pipeline, soweit Base sie braucht: Compilermeldungen und Bewertung eines
/// Builds.</summary>
/// <remarks>
/// Verträge und Beiträge der Build-Pipeline, soweit Base sie braucht (#1455,
/// Modulregel 6): Base reicht dem Modul atlas.buildpipeline die
/// gelesenen Compilermeldungen jedes Builds (#528) und den Auftrag, einen
/// Build des Benutzers zu bewerten (#530); die Folgen meldet das Modul über
/// IAtlasBuildVerdictListener (Atlas.Plugin.Build.Contract, Announce). Übernimmt
/// keiner die Bewertung (Modul aus), bewertet die Komposition von Base nur nach
/// dem Ergebnis des Compilers (TAtlasBuildVerdicts.Evaluate ohne Basislinie,
/// build.zeroHints und build.warningsAsErrors, die zum Modul gehören) und meldet
/// das ebenso; so laufen Benachrichtigung und Tests nach dem Build (#69) auch
/// ohne Modul.
/// Builds auf Auftrag für andere Module stehen im Vertrag
/// Atlas.IDE.Base.Foundation.BuildPipeline.
/// TAtlasBuildPipeline fragt die Registry bei jedem Aufruf neu; ohne ARegistry
/// gilt die Registry von Base. Fehler eines Beitrags sammelt es als Text (wie
/// TAtlasModuleContributions.ApplySettings), Protokollieren ist Sache des
/// Aufrufers.</remarks>
unit Atlas.IDE.Base.Core.BuildPipeline;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Build.Contract;

type

  /// <summary>Beiträge der Build-Pipeline über die Registry; jeder Aufruf fragt neu.</summary>
  TAtlasBuildPipeline = class
  public
    /// <summary>Meldungen an jeden IAtlasCompilerMessagesListener; Fehler eines Hörers halten die übrigen nicht an
    /// und stehen im Ergebnis.</summary>
    class function MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject): TArray<string>; overload; static;
    /// <summary>Wie die Überladung ohne Registry, mit den Hörern aus ARegistry.</summary>
    class function MessagesRead(const ARegistry: IAtlasModuleRegistry; const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject): TArray<string>; overload; static;
    /// <summary>Ende eines Compilerlaufs (auch Hintergrundprüfung) an jeden IAtlasCompileFinishedListener (#567);
    /// Fehler eines Hörers halten die übrigen nicht an und stehen im Ergebnis.</summary>
    class function Finished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean): TArray<string>; overload; static;
    /// <summary>Wie die Überladung ohne Registry, mit den Hörern aus ARegistry.</summary>
    class function Finished(const ARegistry: IAtlasModuleRegistry; const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject; ASucceeded: Boolean): TArray<string>; overload; static;
    /// <summary>Bewertung über das laufende Modul; False, wenn keines sie übernimmt. Fehler in AFailures.</summary>
    class function Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean; out AFailures: TArray<string>): Boolean; overload; static;
    /// <summary>Wie die Überladung ohne Registry, mit dem Modul aus ARegistry.</summary>
    class function Evaluate(const ARegistry: IAtlasModuleRegistry; const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject; ASucceeded: Boolean; out AFailures: TArray<string>): Boolean; overload;
      static;
    /// <summary>Bewertung an jeden IAtlasBuildVerdictListener (Benachrichtigungszentrale, Tests nach dem Build);
    /// Fehler eines Hörers halten die übrigen nicht an und stehen im Ergebnis.</summary>
    class function Announce(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict): TArray<string>; overload; static;
    /// <summary>Wie die Überladung ohne Registry, mit den Hörern aus ARegistry.</summary>
    class function Announce(const ARegistry: IAtlasModuleRegistry; const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict): TArray<string>; overload; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Text.LogMarks;

{ TAtlasBuildPipeline }

class function TAtlasBuildPipeline.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject): TArray<string>;
begin
  Result := MessagesRead(AtlasModuleRegistry, AMessages, AProject);
end;

class function TAtlasBuildPipeline.MessagesRead(const ARegistry: IAtlasModuleRegistry;
  const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject): TArray<string>;
var
  mItem: IInterface;
  mListener: IAtlasCompilerMessagesListener;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(ARegistry, IAtlasCompilerMessagesListener) do
  begin
    if Supports(mItem, IAtlasCompilerMessagesListener, mListener) then
      try
        mListener.MessagesRead(AMessages, AProject);
      except
        on E: Exception do
          Result := Result + [E.ClassName + ': ' + TLogMarks.Text(E.Message)];
      end;
  end;
end;

class function TAtlasBuildPipeline.Finished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean): TArray<string>;
begin
  Result := Finished(AtlasModuleRegistry, AMessages, AProject, ASucceeded);
end;

class function TAtlasBuildPipeline.Finished(const ARegistry: IAtlasModuleRegistry;
  const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean): TArray<string>;
var
  mItem: IInterface;
  mListener: IAtlasCompileFinishedListener;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(ARegistry, IAtlasCompileFinishedListener) do
  begin
    if Supports(mItem, IAtlasCompileFinishedListener, mListener) then
      try
        mListener.CompileFinished(AMessages, AProject, ASucceeded);
      except
        on E: Exception do
          Result := Result + [E.ClassName + ': ' + TLogMarks.Text(E.Message)];
      end;
  end;
end;

class function TAtlasBuildPipeline.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean; out AFailures: TArray<string>): Boolean;
begin
  Result := Evaluate(AtlasModuleRegistry, AMessages, AProject, ASucceeded, AFailures);
end;

class function TAtlasBuildPipeline.Evaluate(const ARegistry: IAtlasModuleRegistry;
  const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  out AFailures: TArray<string>): Boolean;
var
  mItem: IInterface;
  mEvaluator: IAtlasBuildEvaluator;
begin
  Result := False;
  AFailures := nil;
  for mItem in TAtlasModuleContributions.Active(ARegistry, IAtlasBuildEvaluator) do
  begin
    if Supports(mItem, IAtlasBuildEvaluator, mEvaluator) then
      try
        if mEvaluator.Evaluate(AMessages, AProject, ASucceeded) then
        begin
          Exit(True);
        end;
      except
        on E: Exception do
          AFailures := AFailures + [E.ClassName + ': ' + TLogMarks.Text(E.Message)];
      end;
  end;
end;

class function TAtlasBuildPipeline.Announce(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict): TArray<string>;
begin
  Result := Announce(AtlasModuleRegistry, AMessages, AProject, AVerdict);
end;

class function TAtlasBuildPipeline.Announce(const ARegistry: IAtlasModuleRegistry;
  const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  const AVerdict: TAtlasBuildVerdict): TArray<string>;
var
  mItem: IInterface;
  mListener: IAtlasBuildVerdictListener;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(ARegistry, IAtlasBuildVerdictListener) do
  begin
    if Supports(mItem, IAtlasBuildVerdictListener, mListener) then
      try
        mListener.BuildEvaluated(AMessages, AProject, AVerdict);
      except
        on E: Exception do
          Result := Result + [E.ClassName + ': ' + TLogMarks.Text(E.Message)];
      end;
  end;
end;

end.
