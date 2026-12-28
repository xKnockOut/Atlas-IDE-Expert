/// <summary>Lesen aus dem Editorpuffer der IDE und Umrechnen von Positionen. Der Puffer
/// ist UTF-8; LSP-Positionen sind 0-basierte Zeilen und UTF-16-Zeichen, die
/// Schreib- und Lesepositionen der IDE sind Byte-Offsets im Puffer. Dazu die
/// Frage, ob ein Fenster das Editorfenster ist (Tasten und Klicks im Editor).</summary>
unit Atlas.ToolsApi.Editor.Buffer;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  ToolsAPI;

type
  /// <summary>Etwas mit einer Editoransicht tun.</summary>
  TAtlasEditViewProc = reference to procedure(const AView: IOTAEditView);

  TAtlasEditorBuffer = class
  public
    /// <summary>Ganzer Text des Puffers, auch ungespeichert.</summary>
    class function Text(const ABuffer: IOTAEditBuffer): string; static;
    /// <summary>Text der Zeile ALine (1-basiert) ohne Zeilenende; '' hinter dem Dateiende.</summary>
    class function LineText(const AView: IOTAEditView; ALine: Integer): string; static;
    /// <summary>Erste Tabulatorweite der Editoroptionen, sonst 8.</summary>
    class function TabWidth(const ABuffer: IOTAEditBuffer): Integer; static;
    /// <summary>Einrückung je Ebene aus den Editoroptionen (Blockeinrückung), sonst 2 (#399).</summary>
    class function BlockIndent(const ABuffer: IOTAEditBuffer): Integer; static;
    /// <summary>Byte-Offset im UTF-8-Puffer zu Zeile/Zeichen (0-basiert, UTF-16) in AText.</summary>
    class function ByteOffset(const AText: string; ALine, ACharacter: Integer): Integer; static;
    /// <summary>Zeichenindex (0-basiert) zu ALine/ACharacter in AText.</summary>
    class function CharOffset(const AText: string; ALine, ACharacter: Integer): Integer; static;
    /// <summary>Editoransicht der aktuellen Datei, auch wenn der Fokus gerade in Palette, Menü oder einem
    /// angedockten Fenster liegt; nil ohne offene Quelltextdatei.</summary>
    class function ActiveView: IOTAEditView; static;
    /// <summary>Zeigt AView die Datei AFileName? False ohne Ansicht oder Puffer.</summary>
    class function Shows(const AView: IOTAEditView; const AFileName: string): Boolean; static;
    /// <summary>Datei in ActiveView, auch wenn der Fokus in einem anderen Fenster liegt; '' ohne Ansicht.</summary>
    class function ActiveFileName: string; static;
    /// <summary>Name der Unit in ActiveView (Dateiname ohne Endung); '' ohne Ansicht oder für andere Dateien als
    /// .pas.</summary>
    class function ActiveUnitName: string; static;
    /// <summary>Steht die Schreibmarke von ActiveView in AFileName auf Zeile ALine und Spalte AColumn (1-basiert, wie
    /// CursorPos)?</summary>
    class function CursorAt(const AFileName: string; ALine, AColumn: Integer): Boolean; static;
    /// <summary>Oberste Editoransicht der IDE (IOTAEditorServices.TopView); nil ohne. Liegt der Fokus außerhalb des
    /// Editors, kann sie fehlen, siehe ActiveView.</summary>
    class function TopView: IOTAEditView; static;
    /// <summary>Ansicht, in der Code Insight der IDE gerade läuft (IOTACodeInsightServices.GetEditView), sonst
    /// TopView.</summary>
    class function CodeInsightView: IOTAEditView; static;
    /// <summary>Wie TopView, aber nil, wenn die Ansicht keinen Puffer hat.</summary>
    class function TopSourceView: IOTAEditView; static;
    /// <summary>Datei des obersten Editorpuffers (IOTAEditorServices.TopBuffer); '' ohne.</summary>
    class function TopFileName: string; static;
    /// <summary>Ist AWnd das Editorfenster der IDE (TEditControl)?</summary>
    class function IsEditorWindow(AWnd: HWND): Boolean; static;
    /// <summary>Zeigt das aktuelle Modul gerade seinen Formular-Editor statt des Codes? Dann gehören Tasten dem
    /// Designer.</summary>
    class function FormEditorInFront: Boolean; static;
    /// <summary>Ruft AProc mit AView, wenn AView eine Editoransicht ist (Befehle, die sie als IInterface reichen);
    /// sonst nichts.</summary>
    class procedure WithView(const AView: IInterface; const AProc: TAtlasEditViewProc); static;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.BufferText,
  Atlas.Plugin.Editor.TextOffsets;

/// <summary>Ansicht des aktuellen Moduls; bei mehreren Fenstern die zuletzt benutzte.</summary>
function CurrentModuleView: IOTAEditView;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mSource: IOTASourceEditor;
  mEditors: IOTAEditorServices;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.CurrentModule;
  mIndex := 0;
  while (Result = nil) and (mModule <> nil) and (mIndex < mModule.ModuleFileCount) do
  begin
    if Supports(mModule.ModuleFileEditors[mIndex], IOTASourceEditor, mSource) and (mSource.EditViewCount > 0) then
    begin
      Result := mSource.EditViews[0];
    end;
    Inc(mIndex);
  end;
  // Die zuletzt benutzte Ansicht, falls die Datei in mehreren Fenstern offen ist.
  if (Result <> nil) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) and
    (mEditors.TopView <> nil) and (mEditors.TopView.Buffer = Result.Buffer) then
  begin
    Result := mEditors.TopView;
  end;
end;

{ TAtlasEditorBuffer }

class function TAtlasEditorBuffer.Text(const ABuffer: IOTAEditBuffer): string;
var
  mReader: IOTAEditReader;
begin
  mReader := ABuffer.CreateReader;
  Result := TAtlasBufferText.ReadAll(
    function(APosition: Integer; ATarget: PAnsiChar; ACount: Integer): Integer
    begin
      Result := mReader.GetText(APosition, ATarget, ACount);
    end);
end;

class function TAtlasEditorBuffer.LineText(const AView: IOTAEditView; ALine: Integer): string;
const
  cMaxLine = 8192;
var
  mCharPos: TOTACharPos;
  mReader: IOTAEditReader;
  mChunk: AnsiString;
  mCount, mPosition: Integer;
begin
  mCharPos.Line := ALine;
  mCharPos.CharIndex := 0;
  mPosition := AView.CharPosToPos(mCharPos);
  // Unter dem Dateiende liefert der Editor eine Position in der letzten Zeile; deren Text gehört
  // nicht zu ALine (etwa Hover auf Zeile 1800 bei 1793 Zeilen).
  if AView.PosToCharPos(mPosition).Line <> ALine then
  begin
    Exit('');
  end;
  mReader := AView.Buffer.CreateReader;
  SetLength(mChunk, cMaxLine);
  mCount := mReader.GetText(mPosition, PAnsiChar(mChunk), cMaxLine);
  Result := TAtlasBufferText.FirstLine(mChunk, mCount);
end;

class function TAtlasEditorBuffer.TabWidth(const ABuffer: IOTAEditBuffer): Integer;
var
  mStops: string;
begin
  mStops := '';
  if ABuffer.BufferOptions <> nil then
  begin
    mStops := ABuffer.BufferOptions.TabStops;
  end;
  Result := TAtlasBufferText.TabWidth(mStops);
end;

class function TAtlasEditorBuffer.BlockIndent(const ABuffer: IOTAEditBuffer): Integer;
var
  mValue: Integer;
begin
  mValue := 0;
  // Blockeinzug steht in den Editoroptionen des Puffers, nicht in BufferOptions.
  if ABuffer.EditOptions <> nil then
  begin
    mValue := ABuffer.EditOptions.BlockIndent;
  end;
  Result := TAtlasBufferText.BlockIndent(mValue);
end;

class function TAtlasEditorBuffer.ByteOffset(const AText: string; ALine, ACharacter: Integer): Integer;
begin
  Result := TAtlasTextOffsets.ByteOffset(AText, ALine, ACharacter);
end;

class function TAtlasEditorBuffer.CharOffset(const AText: string; ALine, ACharacter: Integer): Integer;
begin
  Result := TAtlasTextOffsets.CharOffset(AText, ALine, ACharacter);
end;

class function TAtlasEditorBuffer.Shows(const AView: IOTAEditView; const AFileName: string): Boolean;
begin
  Result := (AView <> nil) and (AView.Buffer <> nil) and TPathKeys.Same(AView.Buffer.FileName, AFileName);
end;

class function TAtlasEditorBuffer.ActiveFileName: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

class function TAtlasEditorBuffer.ActiveUnitName: string;
begin
  Result := ActiveFileName;
  if SameText(ExtractFileExt(Result), '.pas') then
  begin
    Result := ChangeFileExt(ExtractFileName(Result), '');
  end
  else
  begin
    Result := '';
  end;
end;

class function TAtlasEditorBuffer.ActiveView: IOTAEditView;
begin
  // Zuerst das aktuelle Modul: TopView ist leer, solange der Fokus nicht im Editor liegt
  // (Befehl aus Palette, Hauptmenü oder einem angedockten Fenster).
  Result := CurrentModuleView;
  if Result = nil then
  begin
    Result := TopView;
  end;
end;

class function TAtlasEditorBuffer.CursorAt(const AFileName: string; ALine, AColumn: Integer): Boolean;
var
  mView: IOTAEditView;
begin
  mView := ActiveView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and TPathKeys.Same(mView.Buffer.FileName, AFileName) and
    (mView.CursorPos.Line = ALine) and (mView.CursorPos.Col = AColumn);
end;

class function TAtlasEditorBuffer.TopView: IOTAEditView;
var
  mEditors: IOTAEditorServices;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    Result := mEditors.TopView;
  end;
end;

class function TAtlasEditorBuffer.CodeInsightView: IOTAEditView;
var
  mServices: IOTACodeInsightServices;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTACodeInsightServices, mServices) then
  begin
    mServices.GetEditView(Result);
  end;
  if Result = nil then
  begin
    Result := TopView;
  end;
end;

class function TAtlasEditorBuffer.TopFileName: string;
var
  mEditors: IOTAEditorServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) and (mEditors.TopBuffer <> nil) then
  begin
    Result := mEditors.TopBuffer.FileName;
  end;
end;

class function TAtlasEditorBuffer.TopSourceView: IOTAEditView;
begin
  Result := TopView;
  if (Result <> nil) and (Result.Buffer = nil) then
  begin
    Result := nil;
  end;
end;

class function TAtlasEditorBuffer.IsEditorWindow(AWnd: HWND): Boolean;
var
  mControl: TWinControl;
begin
  mControl := FindControl(AWnd);
  Result := (mControl <> nil) and mControl.ClassNameIs('TEditControl');
end;

class procedure TAtlasEditorBuffer.WithView(const AView: IInterface; const AProc: TAtlasEditViewProc);
var
  mView: IOTAEditView;
begin
  if Supports(AView, IOTAEditView, mView) then
  begin
    AProc(mView);
  end;
end;

class function TAtlasEditorBuffer.FormEditorInFront: Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mForm: IOTAFormEditor;
begin
  Result := False;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mModule := mModules.CurrentModule;
    Result := (mModule <> nil) and Supports(mModule.CurrentEditor, IOTAFormEditor, mForm);
  end;
end;

end.
