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
///   und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ObsoleteBranches.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.ObsoleteBranches.Contract;

type
  TAtlasIdeObsoleteBranches = class
  private class var
    FServices: TAtlasObsoleteServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Lauf vom Holen bis zum Anwenden; ein zweiter Aufruf solange tut nichts.</summary>
    FBusy: Boolean;
  private
    /// <summary>Gibt AText als Meldung aus.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Beendet den Lauf und meldet AText.</summary>
    class procedure Fail(const AText: string); static;
    /// <summary>Übernimmt die Antwort zur Anfrage ARequest, wenn sie noch gilt, und bietet die Änderung an.</summary>
    class procedure Arrived(ARequest: Integer; const AAnswer: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasObsoleteServices); static;
    /// <summary>Vergisst die Dienste; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Die Zweige des aktiven Projekts holen, in der Vorschau zeigen und auf Wunsch auflösen.</summary>
    class procedure Execute; static;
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

{ TAtlasIdeObsoleteBranches }

class procedure TAtlasIdeObsoleteBranches.Install(const AServices: TAtlasObsoleteServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeObsoleteBranches.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasObsoleteServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
end;

class procedure TAtlasIdeObsoleteBranches.Say(const AText: string);
var
  mMessage: TProc<string>;
begin
  mMessage := FServices.Message;
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if Assigned(mMessage) then
  begin
    mMessage(AText);
  end;
end;

class procedure TAtlasIdeObsoleteBranches.Fail(const AText: string);
begin
  FBusy := False;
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

class procedure TAtlasIdeObsoleteBranches.Execute;
var
  mProject: string;
  mRequest: Integer;
begin
  if not FInstalled or FBusy then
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
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not (Assigned(FServices.Run) and FServices.Run(cAtlasObsoleteBranchesCommand, Arguments(mProject), cTimeoutMs,
    procedure(AAnswer: string)
    begin
      Arrived(mRequest, AAnswer);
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
  mOutcome: TAtlasWorkspaceEditResult;
begin
  Result := '';
  if not AServices.CodeEdits.Confirm(TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Title, [AMinimum]),
    TAtlasObsoleteStrings.Fmt(TAtlasObsoleteTextId.Hint, [ABranches, AFiles]),
    TAtlasObsoleteStrings.Text(TAtlasObsoleteTextId.Apply), AEdit) then
  begin
    Exit;
  end;
  mOutcome := AServices.CodeEdits.Apply(AEdit, TAtlasUnopenedPolicy.OpenInEditor,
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

class procedure TAtlasIdeObsoleteBranches.Arrived(ARequest: Integer; const AAnswer: string);
var
  mRoot: TJSONValue;
  mEdit: TLspWorkspaceEdit;
  mMinimum: string;
  mBranches, mFiles: Integer;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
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
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    var
      mMessage: string;
    begin
      mMessage := '';
      if FInstalled and (ARequest = FRequest) then
      begin
        mMessage := Present(FServices, mEdit, mMinimum, mBranches, mFiles);
      end;
      FBusy := False;
      if mMessage <> '' then
      begin
        Say(mMessage);
      end;
    end);
end;

end.
