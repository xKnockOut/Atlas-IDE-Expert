/// <summary>Legt Hover-Tooltip, Parameter-Hint und Inlay-Hints mit ihren Fenstern, Regeln und Quellen an.</summary>
/// <remarks>
/// Legt Hover-Tooltip (#442), Parameter-Hint (#436) und Inlay-Hints (#401) der Editor-Features an: die Fenster und
/// Editor-Anbindungen (Hosting) mit ihren Entscheidungen (Providers.Rules) und den Quellen aus dem Kern. Die
/// Editor-Features (Composition.FeatureSet) bekommen nur die Fabriken und halten von jedem Feature seine
/// Handgriffe (TAtlasEditorFeaturePart). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.Features;

interface

uses
  Atlas.IDE.Base.Shell.Session.Editors,
  Atlas.IDE.Editor.Shell.Composition.FeatureSet;

/// <summary>Vervollständigung der Sitzung AHooks mit den Quellen aus dem Kern (EditorAdapters), die Features mit
/// ihren Entscheidungen und die Code-Aktionen der Editor-Befehle.</summary>
function FeatureFactories(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureFactories;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Editor.Completion.Hosting.Editor,
  Atlas.IDE.Editor.Completion.Hosting.Feature,
  Atlas.IDE.Editor.Completion.Composition.Parts,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.IDE.Editor.Shell.Commands.Editor,
  Atlas.IDE.Editor.Adapters.EditorElements,
  Atlas.IDE.Editor.TestUnitLens.Composition,
  Atlas.IDE.Editor.Shell.Composition.EditorAdapters,
  Atlas.IDE.Editor.Shell.Composition.HoverServices,
  Atlas.IDE.Editor.Structure.Contract,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.Editor,
  Atlas.IDE.Editor.Signature.Providers.Rules,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Hosting.EditorContent,
  Atlas.IDE.Editor.Hover.Hosting.Editor,
  Atlas.IDE.Editor.Hover.Providers.Rules,
  Atlas.IDE.Editor.InlayHints.Contract,
  Atlas.IDE.Editor.InlayHints.Hosting.Editor,
  Atlas.IDE.Editor.InlayHints.Providers.Rules;

/// <summary>Probleme an einer Stelle, wenn Base sie gerade anbietet (IAtlasProblemsAt).</summary>
function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
var
  mSource: IAtlasProblemsAt;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemsAt, mSource) then
  begin
    Result := mSource.ProblemsAt(AFileName, ALine, ACharacter);
  end;
end;

/// <summary>Laufende Sitzung oder Start im Hauptthread (Hover).</summary>
function EnsuredSession(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasHoverSessionFunc;
var
  mEnsure: TFunc<Boolean>;
  mRunning: TFunc<TLspSession>;
begin
  mEnsure := AHooks.EnsureSession;
  mRunning := AHooks.RunningSession;
  Result :=
    function: TLspSession
    begin
      Result := nil;
      if mEnsure() then
      begin
        Result := mRunning();
      end;
    end;
end;

/// <summary>Protokoll des Hovers: AHooks.Diagnose.</summary>
function HoverLogOf(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasHoverLogFunc;
var
  mDiagnose: TProc<string>;
begin
  mDiagnose := AHooks.Diagnose;
  Result :=
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end;
end;

/// <summary>Bedient Atlas die Datei (AHooks.Handles)?</summary>
function HandlesOf(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasHoverHandlesFunc;
var
  mHandles: TFunc<string, Boolean>;
begin
  mHandles := AHooks.Handles;
  Result :=
    function(const AFileName: string): Boolean
    begin
      Result := mHandles(AFileName);
    end;
end;

/// <summary>Teil zum Objekt AObject: AShutdown und AOpen (je nil: nichts), Release gibt AObject frei.</summary>
function PartOf(AObject: TObject; const AShutdown: TProc; const AOpen: TFunc<Boolean>): TAtlasEditorFeaturePart;
begin
  Result.Open := AOpen;
  Result.Shutdown := AShutdown;
  Result.Release :=
    procedure
    begin
      AObject.Free;
    end;
end;

function HoverShutdownOf(AHover: TAtlasEditorHover): TProc;
begin
  Result :=
    procedure
    begin
      AHover.Shutdown;
    end;
end;

/// <summary>Quelltext unter dem mitlaufenden Kopf (Composition des Features Struktur) für den Hover.</summary>
function StickySource: TAtlasHoverStickySource;
begin
  Result :=
    function(const AView: IOTAEditView; AX, AY, AColumn: Integer; out ALine, AIndex: Integer):
      TAtlasHoverStickyHit
    begin
      case TAtlasIdeStickyScroll.SourceAt(AView, AX, AY, AColumn, ALine, AIndex) of
        TAtlasStickyHit.Source:
          Result := TAtlasHoverStickyHit.Source;
        TAtlasStickyHit.Covered:
          Result := TAtlasHoverStickyHit.Covered;
      else
        Result := TAtlasHoverStickyHit.None;
      end;
    end;
end;

/// <summary>Eigener Hover-Tooltip (#442) mit seinen Entscheidungen.</summary>
function NewHoverPart(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeaturePart;
var
  mRules: IAtlasHoverRules;
  mHover: TAtlasEditorHover;
begin
  mRules := TAtlasHoverRules.Create;
  mHover := TAtlasEditorHover.Create(EnsuredSession(AHooks), mRules, HoverLogOf(AHooks), ProblemsAt,
    HandlesOf(AHooks), EditorHoverServices);
  mHover.StickySource := StickySource();
  Result := PartOf(mHover, HoverShutdownOf(mHover), nil);
end;

/// <summary>Server läuft und Sitzung initialisiert; startet keinen Server (Inlay-Hints).</summary>
function ReadySessionOf(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasInlayHintsSessionFunc;
var
  mReady: TFunc<TLspSession>;
begin
  mReady := AHooks.ReadySession;
  Result :=
    function: TLspSession
    begin
      Result := mReady();
    end;
end;

/// <summary>Klick auf die Marke „braucht kein Self“ (#686): dieselbe Auswahl wie Strg+.</summary>
function OpenCodeActions: TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeEditorCommands.CodeActions;
    end;
end;

/// <summary>Inlay-Hints (#401) mit ihren Entscheidungen; startet keinen Server.</summary>
function NewInlayHintsPart(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeaturePart;
var
  mRules: IAtlasInlayRules;
begin
  mRules := TAtlasInlayRules.Create;
  Result := PartOf(TAtlasEditorInlayHints.Create(ReadySessionOf(AHooks), mRules, OpenCodeActions(),
    TAtlasEditorElements.Proxy), nil, nil);
end;

/// <summary>Laufende Sitzung, nie ein Start (Parameter-Hint im Hauptthread).</summary>
function RunningSessionOf(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasSessionFunc;
var
  mRunning: TFunc<TLspSession>;
begin
  mRunning := AHooks.RunningSession;
  Result :=
    function: TLspSession
    begin
      Result := mRunning();
    end;
end;

/// <summary>Protokoll des Parameter-Hints: AHooks.Diagnose.</summary>
function SignatureLogOf(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasLogFunc;
var
  mDiagnose: TProc<string>;
begin
  mDiagnose := AHooks.Diagnose;
  Result :=
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end;
end;

function CompletionOpenOf(const ACompletionOpen: TFunc<Boolean>): TAtlasBoolFunc;
begin
  Result :=
    function: Boolean
    begin
      Result := ACompletionOpen();
    end;
end;

function SignatureShutdownOf(ASignature: TAtlasEditorSignature): TProc;
begin
  Result :=
    procedure
    begin
      ASignature.Shutdown;
    end;
end;

function SignatureOpenOf(ASignature: TAtlasEditorSignature; const AEditView: TFunc<IOTAEditView>): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ASignature.Invoke(AEditView());
    end;
end;

/// <summary>Parameter-Hint (#436) mit seinen Entscheidungen; Quelle ist der Server.</summary>
function NewSignaturePart(const AHooks: TAtlasCodeInsightEditorHooks;
  const ACompletionOpen: TFunc<Boolean>): TAtlasEditorFeaturePart;
var
  mRules: IAtlasSignatureRules;
  mSignature: TAtlasEditorSignature;
begin
  mRules := TAtlasSignatureRules.Create;
  mSignature := TAtlasEditorSignature.Create(EditorSignatureSource(RunningSessionOf(AHooks)), mRules,
    CompletionOpenOf(ACompletionOpen), SignatureLogOf(AHooks), EditorSignatureProbes);
  Result := PartOf(mSignature, SignatureShutdownOf(mSignature), SignatureOpenOf(mSignature, AHooks.EditView));
end;

/// <summary>Vervollständigung der Sitzung mit den Quellen aus dem Kern (EditorAdapters); Enter auf einem nicht
/// sichtbaren Mitglied (#2108) bietet Sichtbarkeit anheben und Eigenschaft anlegen an, dieselbe Auswahl wie Strg+;
/// die im Detailpanel gezeigte Überladung gilt auch im Parameter-Hint (#425).</summary>
function CompletionParts(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasCompletionFeatureParts;
begin
  // Aufgerufen im Zeitlimit-Arbeiter (#493): nur eine laufende Sitzung, nie ein Start.
  Result.RunningSession := AHooks.RunningSession;
  Result.Diagnose := AHooks.Diagnose;
  Result.EditView := AHooks.EditView;
  Result.Sources :=
    function(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc): TAtlasCompletionSources
    begin
      Result := EditorCompletionSources(ASession, ALog);
    end;
  Result.OfferActions :=
    procedure(const AActions: TArray<TLspCodeAction>)
    begin
      TAtlasIdeEditorCommands.OfferActions(AActions);
    end;
  Result.PreferOverload :=
    procedure(AName: string; AIndex: Integer)
    begin
      TAtlasEditorSignature.PreferOverload(AName, AIndex);
    end;
  Result.Snippets := EditorSnippetLibrary;
end;

/// <summary>Klick auf die Testunit-Lens (#189): zwischen Unit und Testunit wechseln.</summary>
function SwitchTestUnit: TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeEditorCommands.SwitchTestUnit;
    end;
end;

function FeatureFactories(const AHooks: TAtlasCodeInsightEditorHooks): TAtlasEditorFeatureFactories;
begin
  Result.NewCompletion := TAtlasCompletionParts.FeatureFactory(CompletionParts(AHooks));
  Result.NewSignature := NewSignaturePart;
  Result.NewHover := NewHoverPart;
  Result.NewInlayHints := NewInlayHintsPart;
  // Code Lens zur Testunit (#189).
  Result.NewTestUnitLens :=
    function(const ASession: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc): TObject
    begin
      Result := TAtlasTestUnitLensComposition.NewLens(ASession, ARun, TAtlasEditorElements.Proxy, SwitchTestUnit());
    end;
end;

end.
