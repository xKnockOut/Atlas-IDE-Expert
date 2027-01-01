/// <summary>„Veraltete Versionszweige auflösen …“ in der IDE: Antwort des Servers lesen und den WorkspaceEdit in der
/// Vorschau anbieten.</summary>
/// <remarks>
/// „Veraltete Versionszweige auflösen …“ (#574) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): offene Puffer an den Server, dann
///   atlas.server.obsoleteBranches im Hintergrund für das aktive Projekt. Die Antwort nennt die Dateien mit veralteten
///   Zweigen, die älteste unterstützte Version (versions.minimum) und den WorkspaceEdit, der sie auflöst.
/// - Die Vorschau von IAtlasCodeEdits zeigt ihn (je Datei Zeile, vorher, nachher) wie beim Umbenennen; übernommen wird
///   er als eine Aktion mit einem Rückgängig-Schritt je Datei. Offene Dateien ändern ihren Puffer, andere öffnet die
///   IDE im Editor.
/// - Ein zweiter Aufruf, solange einer läuft, tut nichts; eine Antwort nach dem Abmelden oder nach einer neueren
///   Anfrage fällt weg.
/// - Dienste (Befehl im Hintergrund, Änderungen am Code, Meldungen) reicht die Shell als TAtlasObsoleteServices herein
///   und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ObsoleteBranches.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ObsoleteBranches.Contract;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasObsoleteBranchesService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasObsoleteServices;
    /// <summary>Gibt AText als Meldung aus.</summary>
    procedure Say(const AText: string);
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    procedure Fail(const AText: string);
    /// <summary>Übernimmt die Antwort zur noch gültigen Anfrage ARequest, und bietet die Änderung an.</summary>
    procedure Arrived(ARequest: Integer; const AAnswer: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasObsoleteServices);
    /// <summary>Die Zweige des aktiven Projekts holen, in der Vorschau zeigen und auf Wunsch auflösen.</summary>
    procedure Execute;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Build.ObsoleteBranches.Hosting.Texts;

const
  /// <summary>Wartezeit auf die Antwort: Der Server liest alle Dateien des Projekts; die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 120000;

{ TAtlasObsoleteBranchesService }

constructor TAtlasObsoleteBranchesService.Create(const AServices: TAtlasObsoleteServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasObsoleteBranchesService.Forget;
begin
  FServices := Default(TAtlasObsoleteServices);
end;

procedure TAtlasObsoleteBranchesService.Say(const AText: string);
var
  mMessage: TProc<string>;
begin
  mMessage := FServices.Message;
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if Assigned(mMessage) then
  begin
    mMessage(AText);
  end;
end;

procedure TAtlasObsoleteBranchesService.Fail(const AText: string);
begin
  Busy := False;
  Say(AText);
end;

/// <summary>Argumente des Befehls: das Projekt als JSON-Array.</summary>
function Arguments(const AProject: string): string;
var
  mOptions: TJSONObject;
  mList: TJSONArray;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('project', AProject);
  mList := TJSONArray.Create;
  try
    mList.AddElement(mOptions);
    Result := mList.ToJSON([]);
  finally
    mList.Free;
  end;
end;

procedure TAtlasObsoleteBranchesService.Execute;
var
  mSelf: IAtlasDialogFlow;
  mProject: string;
  mRequest: Integer;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if mProject = '' then
  begin
    Say(TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.NoProject));
    Exit;
  end;
  if FServices.CodeEdits = nil then
  begin
    Say(TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.NoCodeEdits));
    Exit;
  end;
  // Der Server rechnet mit dem Stand im Editor, nicht mit dem auf der Platte.
  FServices.CodeEdits.SyncOpenBuffers;
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not (Assigned(FServices.Run) and FServices.Run(cAtlasObsoleteBranchesCommand, Arguments(mProject), cTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        Arrived(mRequest, AAnswer);
      end;
    end)) then
  begin
    Fail(TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.NoServer));
  end;
end;

/// <summary>Vorschau und Übernahme von AEdit; die Meldung für die Meldungsansicht, '' wenn der Benutzer verzichtet.
/// </summary>
function Present(const AServices: TAtlasObsoleteServices; const AEdit: TLspWorkspaceEdit; const AMinimum: string;
  ABranches, AFiles: Integer): string;
var
  mEdits: IAtlasCodeEdits;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  Result := '';
  // Während der Vorschau kann das Modul gehen und die Dienste leeren.
  mEdits := AServices.CodeEdits;
  if not mEdits.Confirm(TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Title, [AMinimum]),
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Hint, [ABranches, AFiles]),
    TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.Apply), AEdit) then
  begin
    Exit;
  end;
  mOutcome := mEdits.Apply(AEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.Action));
  if mOutcome.Error <> '' then
  begin
    Result := TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Failed, [mOutcome.Error]);
  end
  else
  begin
    Result := TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Done, [ABranches, AFiles, AMinimum]);
  end;
end;

procedure TAtlasObsoleteBranchesService.Arrived(ARequest: Integer; const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mRoot: TJSONValue;
  mEdit: TLspWorkspaceEdit;
  mMinimum: string;
  mBranches, mFiles: Integer;
begin
  mRoot := nil;
  if AAnswer <> '' then
  begin
    mRoot := TJSONValue.ParseJSONValue(AAnswer);
  end;
  try
    if not (mRoot is TJSONObject) then
    begin
      Fail(TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.NoAnswer));
      Exit;
    end;
    mMinimum := TJsonRead.Text(TJSONObject(mRoot), 'minimum');
    mBranches := TJsonRead.Int(TJSONObject(mRoot), 'branches');
    mFiles := Length(TJsonRead.Objects(TJSONObject(mRoot), 'files'));
    mEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(mRoot).GetValue('edit'));
  finally
    mRoot.Free;
  end;
  if mEdit.IsEmpty then
  begin
    Fail(TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Nothing, [mMinimum]));
    Exit;
  end;
  // Die Vorschau ist modal: erst nach der Antwort, nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    var
      mMessage: string;
    begin
      mMessage := '';
      if mSelf.Take(ARequest) then
      begin
        mMessage := Present(FServices, mEdit, mMinimum, mBranches, mFiles);
      end;
      Busy := False;
      if mMessage <> '' then
      begin
        Say(mMessage);
      end;
    end);
end;

end.
