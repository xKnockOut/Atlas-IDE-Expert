/// <summary>Pfad-Editor in der IDE: zeigt den Dialog für den Suchpfad des Projekts oder den Bibliothekspfad und
/// schreibt nach Übernehmen.</summary>
/// <remarks>
/// Pfad-Editor (#781) in der IDE: Execute zeigt den modalen Dialog (Atlas.IDE.Build.PathEditor.Hosting.Dialog) für den
/// Suchpfad des aktiven Projekts oder den Bibliothekspfad der IDE. Die Listen liefert Load, Prüfung und Makros liefern
/// Expand und Probe; geschrieben wird erst nach Übernehmen, in einem Schritt für alle geänderten Ebenen (Store), danach
/// nennt eine Meldung, was sich geändert hat. Abbrechen und Esc verwerfen alles.
/// Dienste (Listen lesen und schreiben, Ordnerauswahl, Zwischenablage, Meldungen) reicht die Shell als
/// TAtlasPathEditorServices herein und nimmt sie beim Abmelden zurück (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.PathEditor.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.PathList.Contract,
  Atlas.IDE.Build.PathEditor.Contract;

type
  TAtlasIdePathEditor = class
  private class var
    FServices: TAtlasPathEditorServices;
    FInstalled: Boolean;
    /// <summary>Meldungsansicht; nil nach Uninstall.</summary>
    FSay: TProc<string>;
    /// <summary>Ein Aufruf vom Öffnen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
  private
    /// <summary>Gibt AText als Meldung aus.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Liest die Liste der Art AKind in ASource; False mit Meldung, wenn es keine gibt.</summary>
    class function Load(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean; static;
    /// <summary>Zeigt den Dialog für ASource und schreibt nach Übernehmen.</summary>
    class procedure ShowEditor(const ASource: TAtlasPathSource); static;
    /// <summary>Schreibt die geänderten Ebenen AChanged und meldet, was sich geändert hat; ohne Änderungen nur die
    /// Meldung.</summary>
    class procedure Commit(const AEdited: TAtlasPathSource; const AChanged: TArray<Integer>;
      const ASummary: TAtlasPathSummary); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasPathEditorServices); static;
    /// <summary>Vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Dialog für die Pfadliste AKind zeigen und das Übernommene schreiben.</summary>
    class procedure Execute(AKind: TAtlasPathKind); static;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Projects.PathEditor,
  Atlas.IDE.Build.PathEditor.Hosting.Texts,
  Atlas.IDE.Build.PathEditor.Hosting.Dialog;

{ TAtlasIdePathEditor }

class procedure TAtlasIdePathEditor.Install(const AServices: TAtlasPathEditorServices);
begin
  FServices := AServices;
  FSay := AServices.Message;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdePathEditor.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasPathEditorServices);
  FSay := nil;
  FBusy := False;
end;

class procedure TAtlasIdePathEditor.Message(const AText: string);
begin
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if Assigned(FSay) then
  begin
    FSay(AText);
  end;
end;

class function TAtlasIdePathEditor.Load(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;
begin
  ASource := Default(TAtlasPathSource);
  Result := Assigned(FServices.Load) and FServices.Load(AKind, ASource) and (Length(ASource.Levels) > 0);
  if not Result then
  begin
    if AKind = TAtlasPathKind.Search then
    begin
      Message(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NoProject));
    end
    else
    begin
      Message(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.NoLists));
    end;
  end;
end;

class procedure TAtlasIdePathEditor.Execute(AKind: TAtlasPathKind);
var
  mSource: TAtlasPathSource;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  FBusy := True;
  try
    if Load(AKind, mSource) then
    begin
      ShowEditor(mSource);
    end;
  finally
    FBusy := False;
  end;
end;

class procedure TAtlasIdePathEditor.ShowEditor(const ASource: TAtlasPathSource);
var
  mEditor: TAtlasPathEditor;
  mDialog: TAtlasPathEditorDialog;
  mChanged: TArray<Integer>;
  mSummary: TAtlasPathSummary;
  mApplied: Boolean;
  mEdited: TAtlasPathSource;
begin
  mEditor := TAtlasPathEditor.Create(ASource, FServices.Expand, FServices.Probe);
  try
    mDialog := TAtlasPathEditorDialog.CreateDialog(nil, mEditor, FServices,
      TAtlasPathEditorStrings.Title(ASource.Kind, ChangeFileExt(ExtractFileName(ASource.Project), '')));
    try
      mApplied := mDialog.ShowModal = mrOk;
    finally
      mDialog.Free;
    end;
    // Erst nach dem Schließen: Die Dienste schreiben in Projekt und Registry der IDE.
    mChanged := nil;
    mEdited := mEditor.Source;
    mSummary := mEditor.Summary;
    if mApplied then
    begin
      mChanged := mEditor.ChangedLevels;
    end;
  finally
    mEditor.Free;
  end;
  if mApplied then
  begin
    Commit(mEdited, mChanged, mSummary);
  end;
end;

class procedure TAtlasIdePathEditor.Commit(const AEdited: TAtlasPathSource; const AChanged: TArray<Integer>;
  const ASummary: TAtlasPathSummary);
begin
  if Length(AChanged) = 0 then
  begin
    Message(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.Unchanged));
  end
  else if Assigned(FServices.Store) and FServices.Store(AEdited, AChanged) then
  begin
    Message(TAtlasPathEditorStrings.SavedText(AEdited.Kind, ASummary));
  end
  else
  begin
    Message(TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.StoreFailed));
  end;
end;

end.
