/// <summary>„Fortlaufende Werte einfügen“ an allen Einfügemarken über eine Leiste über dem Editor.</summary>
/// <remarks>
/// „Fortlaufende Werte einfügen“ an allen Einfügemarken (#2559): Die Taste keys.multiCursorSequence öffnet über dem
/// Editor die Leiste (Atlas.IDE.Editor.MultiCursor.Hosting.SequenceBar). Startwert ist die Zahl, die an der ersten
/// Marke markiert ist, sonst 0. Jede Änderung zeigt die Werte in der Leiste; Enter bzw. „Übernehmen“ fügt sie wie aus
/// der Zwischenablage ein (je Marke ein Wert, ein Rückgängig-Schritt), Esc schließt ohne Änderung. Die Werte rechnen
/// die Regeln des Features (IAtlasMultiCursorRules.Sequence). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Hosting.Sequence;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.Plugin.Editor.Contract,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Hosting.SequenceBar,
  Atlas.ToolsApi.EditorBars.Host;

type
  TAtlasIdeCaretSequence = class
  private const
    /// <summary>Name des Leisten-Hosts im Protokoll.</summary>
    cHostName = 'Fortlaufende Werte';
  private class var
    /// <summary>Leiste des laufenden Editorteils (für die Taste); nil ohne.</summary>
    FCurrent: TAtlasIdeCaretSequence;
  private
    FRules: IAtlasMultiCursorRules;
    FSession: IAtlasMultiCursorSession;
    FBusy: TFunc<Boolean>;
    FSurfaceOf: TAtlasEditSurfaceFactory;
    FHost: TAtlasEditorBarHost;
    /// <summary>Die offene Leiste; nil, solange keine offen ist.</summary>
    FBar: TAtlasCaretSequenceBar;
    /// <summary>Puffer der aktiven Ansicht; nil ohne.</summary>
    function ActiveSurface: IAtlasEditSurface;
    /// <summary>Leiste über dem Editor anlegen, verborgen, in den Farben der IDE.</summary>
    function CreateBar: TControl;
    /// <summary>Werte zu den Feldern der Leiste; False bei ungültiger Eingabe oder ohne Zusatzmarken.</summary>
    function Values(out AValues: TArray<string>; out APasteText: string): Boolean;
    /// <summary>Eingaben geändert: Vorschau der Werte bzw. den Hinweis in der Leiste zeigen.</summary>
    procedure Changed;
    /// <summary>Werte an allen Marken einfügen, als ein Rückgängig-Schritt; bei ungültigen Eingaben nur die
    /// Vorschau.</summary>
    procedure Apply;
    /// <summary>Leiste schließen, ohne etwas einzufügen.</summary>
    procedure Close;
    /// <summary>Leiste öffnen; False, wenn die Mehrfachmarken aus sind, die IDE beschäftigt ist oder kein Editor offen
    /// ist.</summary>
    function Open: Boolean;
  public
    /// <summary>ARules rechnet die Werte, ASession fügt ein, ABusy: Vervollständigung offen oder Platzhalter-Modus
    /// aktiv? ASurfaceOf liefert den Puffer einer Ansicht.</summary>
    constructor Create(const ARules: IAtlasMultiCursorRules; const ASession: IAtlasMultiCursorSession;
      const ABusy: TFunc<Boolean>; const ASurfaceOf: TAtlasEditSurfaceFactory);
    destructor Destroy; override;
    /// <summary>Taste keys.multiCursorSequence: Leiste öffnen; False gibt die Taste an die IDE (abgeschaltet,
    /// gesperrt, kein Editor).</summary>
    class function TryOpen: Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Editor.MultiCursor.Hosting.Texts;

{ TAtlasIdeCaretSequence }

constructor TAtlasIdeCaretSequence.Create(const ARules: IAtlasMultiCursorRules;
  const ASession: IAtlasMultiCursorSession; const ABusy: TFunc<Boolean>;
  const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  inherited Create;
  FRules := ARules;
  FSession := ASession;
  FBusy := ABusy;
  FSurfaceOf := ASurfaceOf;
  FHost := TAtlasEditorBarHost.Create(cHostName, TAtlasFeature.MultiCursor,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  FHost.Placement.DockTop;
  FHost.OnRemoved :=
    procedure(ABar: TControl)
    begin
      if ABar = FBar then
      begin
        FBar := nil;
      end;
    end;
  FCurrent := Self;
end;

destructor TAtlasIdeCaretSequence.Destroy;
begin
  if FCurrent = Self then
  begin
    FCurrent := nil;
  end;
  FBar := nil;
  FreeAndNil(FHost);
  FSession := nil;
  FRules := nil;
  FBusy := nil;
  inherited Destroy;
end;

function TAtlasIdeCaretSequence.ActiveSurface: IAtlasEditSurface;
begin
  Result := FSurfaceOf(TAtlasEditorBuffer.ActiveView);
end;

function TAtlasIdeCaretSequence.CreateBar: TControl;
var
  mBar: TAtlasCaretSequenceBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasCaretSequenceBar.Create(nil);
  mHost := FHost;
  mBar.Visible := False;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasEditorSettings.Current.BreadcrumbsIdeColors));
  mBar.OnChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.MultiCursor,
        procedure
        begin
          Changed;
        end);
    end;
  mBar.OnApply :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.MultiCursor,
        procedure
        begin
          Apply;
        end);
    end;
  mBar.OnCancel :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.MultiCursor,
        procedure
        begin
          Close;
        end);
    end;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Result := mBar;
end;

function TAtlasIdeCaretSequence.Values(out AValues: TArray<string>; out APasteText: string): Boolean;
var
  mInput: TAtlasCaretSequenceInput;
begin
  AValues := nil;
  APasteText := '';
  mInput := Default(TAtlasCaretSequenceInput);
  Result := (FBar <> nil) and FSession.Active and TryStrToInt64(Trim(FBar.StartText), mInput.Start) and
    TryStrToInt64(Trim(FBar.StepText), mInput.Step);
  if Result then
  begin
    mInput.Count := FSession.Count;
    mInput.Format := Trim(FBar.FormatText);
    mInput.Reverse := FBar.Reverse;
    Result := FRules.Sequence(mInput, AValues, APasteText);
  end;
end;

procedure TAtlasIdeCaretSequence.Changed;
var
  mValues: TArray<string>;
  mPasteText: string;
begin
  if FBar = nil then
  begin
    Exit;
  end;
  if not FSession.Active then
  begin
    FBar.SetPreview(TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceNeedsCarets), False);
  end
  else if Values(mValues, mPasteText) then
  begin
    FBar.SetPreview(TAtlasMultiCursorUiTexts.Fmt(TAtlasMultiCursorUiTextId.SequencePreview,
      [string.Join(', ', mValues)]), True);
  end
  else
  begin
    FBar.SetPreview(TAtlasMultiCursorUiTexts.Text(TAtlasMultiCursorUiTextId.SequenceInvalid), False);
  end;
end;

procedure TAtlasIdeCaretSequence.Apply;
var
  mValues: TArray<string>;
  mPasteText: string;
  mSurface: IAtlasEditSurface;
begin
  if not Values(mValues, mPasteText) then
  begin
    Changed;
    Exit;
  end;
  mSurface := ActiveSurface;
  Close;
  if (mSurface <> nil) and FSession.Active then
  begin
    // Wie Einfügen aus der Zwischenablage: je Marke eine Zeile, ein Rückgängig-Schritt.
    FSession.DoPaste(mSurface, mPasteText);
  end;
end;

procedure TAtlasIdeCaretSequence.Close;
var
  mBar: TAtlasCaretSequenceBar;
begin
  mBar := FBar;
  FBar := nil;
  if mBar <> nil then
  begin
    mBar.Visible := False;
    TAtlasIdeEditorWindows.FocusEditor(mBar);
  end;
end;

function TAtlasIdeCaretSequence.Open: Boolean;
var
  mSettings: TAtlasPluginSettings;
  mEditors: INTAEditorServices;
  mText: string;
  mStart: Int64;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and mSettings.MultiCursor and not (Assigned(FBusy) and FBusy()) and
    FHost.Guard and Supports(BorlandIDEServices, INTAEditorServices, mEditors);
  if not Result then
  begin
    Exit;
  end;
  FBar := TAtlasCaretSequenceBar(FHost.EnsureFor(mEditors.TopEditWindow));
  Result := FBar <> nil;
  if not Result then
  begin
    Exit;
  end;
  if not FSession.Selected(ActiveSurface, mText) or not FRules.SequenceStart(mText, mStart) then
  begin
    mStart := 0;
  end;
  FBar.Reset(mStart);
  FBar.Visible := True;
  TAtlasIdeDockWindow.ApplyIdeTheme(FBar);
  Changed;
  FBar.FocusStart;
end;

class function TAtlasIdeCaretSequence.TryOpen: Boolean;
begin
  Result := (FCurrent <> nil) and FCurrent.Open;
end;

end.
