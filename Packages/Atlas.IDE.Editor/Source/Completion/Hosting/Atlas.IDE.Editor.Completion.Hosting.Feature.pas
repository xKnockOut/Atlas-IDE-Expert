/// <summary>Vervollständigung einer Editor-Sitzung: legt die Liste beim ersten Gebrauch an, für CodeInsight und
/// Vorlagen.</summary>
/// <remarks>
/// Vervollständigung einer Editor-Sitzung (#410) für die Editor-Features des Moduls: legt TAtlasEditorCompletion
/// erst beim ersten Gebrauch an und stellt sie als Quelle des CodeInsight-Managers (IAtlasEditorCompletion) und zum
/// Einsetzen von Vorlagen (IAtlasSnippetEditing) bereit. Die Komposition setzt Sitzung, Quellen und Aktionen ein;
/// Release gibt die Liste frei, bevor die Sitzung endet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.Feature;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.EditorSnippets,
  Atlas.IDE.Editor.Completion.Hosting.Editor;

type
  /// <summary>Was die Vervollständigung aus der Sitzung braucht; setzt die Kompositionswurzel ein.</summary>
  TAtlasCompletionFeatureParts = record
    /// <summary>Laufende Sitzung, nie ein Start (aufgerufen im Zeitlimit-Arbeiter, #493).</summary>
    RunningSession: TFunc<TLspSession>;
    Diagnose: TProc<string>;
    /// <summary>Oberer Editor.</summary>
    EditView: TFunc<IOTAEditView>;
    Sources: TAtlasCompletionSourcesFactory;
    /// <summary>Enter auf einem nicht sichtbaren Mitglied (#2108): dieselbe Auswahl wie Strg+.</summary>
    OfferActions: TAtlasOfferActionsProc;
    /// <summary>Überladung aus dem Detailpanel für den nächsten Parameter-Hint merken (#425).</summary>
    PreferOverload: TProc<string, Integer>;
    /// <summary>Vorlagenbibliothek der IDE (#51, #188).</summary>
    Snippets: TAtlasCompletionSnippetLibrary;
  end;

  /// <summary>Vervollständigung einer Editor-Sitzung für CodeInsight-Manager und Vorlagen.</summary>
  TAtlasCompletionFeature = class(TInterfacedObject, IAtlasCompletionFeature, IAtlasEditorCompletion,
    IAtlasSnippetEditing)
  private
    FParts: TAtlasCompletionFeatureParts;
    FOpenSignature: TProc;
    FCompletion: TAtlasEditorCompletion;
    FReleased: Boolean;
    /// <summary>Liste, beim ersten Aufruf angelegt; nil nach Release.</summary>
    function Completion: TAtlasEditorCompletion;
    /// <summary>Oberer Editor, wenn er AFileName zeigt; sonst nil.</summary>
    function ViewOf(const AFileName: string): IOTAEditView;
  public
    /// <summary>AOpenSignature öffnet nach dem Übernehmen mit Klammern den Parameter-Hint (#430).</summary>
    constructor Create(const AParts: TAtlasCompletionFeatureParts; const AOpenSignature: TProc);
    destructor Destroy; override;
    { IAtlasCompletionFeature }
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Shutdown;
    /// <inheritdoc/>
    procedure Release;
    { IAtlasEditorCompletion }
    /// <inheritdoc/>
    function Open(AAutomatic: Boolean): Boolean;
    /// <inheritdoc/>
    function PlaceholdersActive: Boolean;
    /// <inheritdoc/>
    function GuardPending: Boolean;
    { IAtlasSnippetEditing }
    /// <inheritdoc/>
    procedure Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
    /// <inheritdoc/>
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
  end;

implementation

uses
  Atlas.Text.PathKeys;

constructor TAtlasCompletionFeature.Create(const AParts: TAtlasCompletionFeatureParts; const AOpenSignature: TProc);
begin
  inherited Create;
  FParts := AParts;
  FOpenSignature := AOpenSignature;
end;

destructor TAtlasCompletionFeature.Destroy;
begin
  Release;
  inherited;
end;

function TAtlasCompletionFeature.Completion: TAtlasEditorCompletion;
var
  mRunning: TFunc<TLspSession>;
  mDiagnose: TProc<string>;
  mOpenSignature: TProc;
begin
  if (FCompletion = nil) and not FReleased then
  begin
    mRunning := FParts.RunningSession;
    mDiagnose := FParts.Diagnose;
    mOpenSignature := FOpenSignature;
    FCompletion := TAtlasEditorCompletion.Create(
      function: TLspSession
      begin
        Result := mRunning();
      end,
      procedure(const AMessage: string)
      begin
        mDiagnose(AMessage);
      end,
      FParts.Sources);
    FCompletion.OnOfferActions := FParts.OfferActions;
    FCompletion.SnippetLibrary := FParts.Snippets;
    FCompletion.OnPreferOverload := FParts.PreferOverload;
    // Nach "Add(|)" den Parameter-Hint öffnen (#430).
    FCompletion.OnOpenSignature :=
      procedure
      begin
        mOpenSignature();
      end;
  end;
  Result := FCompletion;
end;

function TAtlasCompletionFeature.ViewOf(const AFileName: string): IOTAEditView;
begin
  Result := FParts.EditView();
  if (Result <> nil) and ((Result.Buffer = nil) or not TPathKeys.Same(Result.Buffer.FileName, AFileName)) then
  begin
    Result := nil;
  end;
end;

function TAtlasCompletionFeature.Visible: Boolean;
begin
  Result := (FCompletion <> nil) and FCompletion.Visible;
end;

procedure TAtlasCompletionFeature.Shutdown;
begin
  // Laufende Anfragen der Vervollständigung nutzen die Sitzung noch.
  if FCompletion <> nil then
  begin
    FCompletion.Shutdown;
  end;
end;

procedure TAtlasCompletionFeature.Release;
begin
  FReleased := True;
  FreeAndNil(FCompletion);
end;

function TAtlasCompletionFeature.Open(AAutomatic: Boolean): Boolean;
begin
  Result := (Completion <> nil) and FCompletion.Invoke(FParts.EditView(), AAutomatic);
end;

function TAtlasCompletionFeature.PlaceholdersActive: Boolean;
begin
  Result := (FCompletion <> nil) and FCompletion.PlaceholdersActive;
end;

function TAtlasCompletionFeature.GuardPending: Boolean;
begin
  Result := (Completion <> nil) and FCompletion.GuardPending(FParts.EditView());
end;

procedure TAtlasCompletionFeature.Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
var
  mView: IOTAEditView;
begin
  mView := ViewOf(AFileName);
  if (mView <> nil) and (Completion <> nil) then
  begin
    FCompletion.InsertSnippet(mView, ASnippet);
  end;
end;

procedure TAtlasCompletionFeature.StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
var
  mView: IOTAEditView;
begin
  mView := ViewOf(AFileName);
  if (mView <> nil) and (Completion <> nil) then
  begin
    FCompletion.StartPlaceholders(mView, ABefore, AOffset, AExpansion);
  end;
end;

end.
