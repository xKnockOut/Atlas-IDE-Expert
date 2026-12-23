/// <summary>Commit-Dialog der IDE (Git, SVN, Mercurial): sein Nachrichtenfeld finden, lesen und füllen.</summary>
/// <remarks>
/// Die Open Tools API kennt den Commit-Dialog nicht. Atlas erkennt ihn am Namen der Formularklasse bzw. des Formulars
/// („Commit“). Eigene Fenster zählen nicht: Ihre Klasse beginnt mit „TAtlas“ oder, bei andockbaren mit einem Formular
/// der IDE, ihr Name mit „Atlas“. Das erste beschreibbare, sichtbare Memo ist das Nachrichtenfeld.
/// Gemeinsam für den Präfix des aktiven Issues (Modul Tracker) und den Vorschlag der Commit-Nachricht (#2587, Modul
/// Versionsverwaltung), damit kein Modul das andere braucht. TAtlasCommitDialogWatch nennt jedes Feld nur einmal: Was
/// der Benutzer danach ändert, bleibt. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Windows.CommitDialog;

interface

uses
  System.Generics.Collections,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// <summary>Nachrichtenfeld im Commit-Dialog der IDE.</summary>
  TAtlasCommitDialog = class
  public
    /// <summary>Nachrichtenfeld, wenn AForm ein Commit-Dialog der IDE ist und das Feld ein Fenster hat; sonst nil.
    /// </summary>
    class function MemoOf(AForm: TCustomForm): TCustomMemo; static;
    /// <summary>Nachrichtenfeld des ersten sichtbaren Commit-Dialogs der IDE, auch hinter anderen Fenstern; sonst nil.
    /// </summary>
    class function OpenMemo: TCustomMemo; static;
    /// <summary>Text von AMemo.</summary>
    class function TextOf(AMemo: TCustomMemo): string; static;
    /// <summary>Ersetzt den Text von AMemo; die Schreibmarke steht danach am Ende.</summary>
    class procedure SetText(AMemo: TCustomMemo; const AText: string); static;
  end;

  /// <summary>Nennt das Nachrichtenfeld jedes Commit-Dialogs nur einmal.</summary>
  TAtlasCommitDialogWatch = class
  private
    /// <summary>Fenster der Felder, die Take schon genannt hat.</summary>
    FSeen: TList<THandle>;
    /// <summary>Vergisst Felder, deren Fenster es nicht mehr gibt.</summary>
    procedure ForgetClosed;
  public
    /// <summary>Noch kein Feld genannt.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Nachrichtenfeld von AForm wie TAtlasCommitDialog.MemoOf; nil, wenn es schon genannt wurde.</summary>
    function Take(AForm: TCustomForm): TCustomMemo;
    /// <summary>Vergisst AMemo: Take nennt es noch einmal, etwa weil der Server noch nicht lief.</summary>
    procedure Forget(AMemo: TCustomMemo);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  Vcl.Controls;

const
  /// <summary>Bestandteil des Namens eines Commit-Dialogs (Klasse oder Formular).</summary>
  cCommitMark = 'Commit';
  /// <summary>Anfang der Klassennamen eigener Fenster; sie sind nie der Commit-Dialog der IDE.</summary>
  cOwnPrefix = 'TAtlas';
  /// <summary>Anfang der Formularnamen eigener andockbarer Fenster; ihre Klasse stammt von der IDE.</summary>
  cOwnName = 'Atlas';

type
  /// <summary>Zugriff auf ReadOnly und Text (geschützt in TCustomEdit).</summary>
  TEditAccess = class(TCustomEdit);

/// <summary>Erstes beschreibbares, sichtbares Nachrichtenfeld (Memo) in AControl.</summary>
function FindMessageMemo(AControl: TWinControl): TCustomMemo;
var
  mIndex: Integer;
  mChild: TControl;
begin
  Result := nil;
  mIndex := 0;
  while (Result = nil) and (mIndex < AControl.ControlCount) do
  begin
    mChild := AControl.Controls[mIndex];
    Inc(mIndex);
    if not mChild.Visible then
    begin
      Continue;
    end;
    if (mChild is TCustomMemo) and mChild.Enabled and not TEditAccess(mChild).ReadOnly then
    begin
      Result := TCustomMemo(mChild);
    end
    else if mChild is TWinControl then
    begin
      Result := FindMessageMemo(TWinControl(mChild));
    end;
  end;
end;

/// <summary>Ist AForm ein Commit-Dialog der IDE?</summary>
function IsCommitDialog(AForm: TCustomForm): Boolean;
begin
  Result := (AForm <> nil) and not StartsText(cOwnPrefix, AForm.ClassName) and
    not StartsText(cOwnName, AForm.Name) and
    (ContainsText(AForm.ClassName, cCommitMark) or ContainsText(AForm.Name, cCommitMark));
end;

{ TAtlasCommitDialog }

class function TAtlasCommitDialog.MemoOf(AForm: TCustomForm): TCustomMemo;
begin
  Result := nil;
  if IsCommitDialog(AForm) then
  begin
    Result := FindMessageMemo(AForm);
    if (Result <> nil) and not Result.HandleAllocated then
    begin
      Result := nil;
    end;
  end;
end;

class function TAtlasCommitDialog.OpenMemo: TCustomMemo;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := 0;
  while (Result = nil) and (mIndex < Screen.CustomFormCount) do
  begin
    if Screen.CustomForms[mIndex].Visible then
    begin
      Result := MemoOf(Screen.CustomForms[mIndex]);
    end;
    Inc(mIndex);
  end;
end;

class function TAtlasCommitDialog.TextOf(AMemo: TCustomMemo): string;
begin
  Result := TEditAccess(AMemo).Text;
end;

class procedure TAtlasCommitDialog.SetText(AMemo: TCustomMemo; const AText: string);
begin
  TEditAccess(AMemo).Text := AText;
  AMemo.SelStart := Length(AText);
end;

{ TAtlasCommitDialogWatch }

constructor TAtlasCommitDialogWatch.Create;
begin
  inherited Create;
  FSeen := TList<THandle>.Create;
end;

destructor TAtlasCommitDialogWatch.Destroy;
begin
  FSeen.Free;
  inherited;
end;

procedure TAtlasCommitDialogWatch.ForgetClosed;
var
  mIndex: Integer;
begin
  for mIndex := FSeen.Count - 1 downto 0 do
  begin
    if not IsWindow(FSeen[mIndex]) then
    begin
      FSeen.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasCommitDialogWatch.Forget(AMemo: TCustomMemo);
begin
  FSeen.Remove(AMemo.Handle);
end;

function TAtlasCommitDialogWatch.Take(AForm: TCustomForm): TCustomMemo;
begin
  ForgetClosed;
  Result := TAtlasCommitDialog.MemoOf(AForm);
  if Result <> nil then
  begin
    if FSeen.Contains(Result.Handle) then
    begin
      Result := nil;
    end
    else
    begin
      FSeen.Add(Result.Handle);
    end;
  end;
end;

end.
