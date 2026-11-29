unit Editing.UnitTemplates;

// Gerüste für neue Formulare, Frames, Datenmodule und Komponenten (#299):
// Unit-Text, DFM und die Einträge in .dpr und .dproj, wie die IDE sie anlegt.
// Reine Textfunktionen; Anlegen der Dateien und Öffnen übernimmt der Aufrufer.

interface

uses
  Atlas.Common.Documents.Contract;

type
  TFormKind = (Form, Frame, DataModule);

  /// <summary>Was die Unit eines neuen Formulars enthält.</summary>
  TFormUnitSpec = record
    UnitName: string;
    ClassName: string;
    /// <summary>Vorfahr; leer = Standard der Art.</summary>
    Ancestor: string;
    /// <summary>Unit des Vorfahren; kommt zusätzlich ins uses, wenn nicht leer.</summary>
    AncestorUnit: string;
    Kind: TFormKind;
    /// <summary>Globale Variable für die Instanz anlegen.</summary>
    GlobalVariable: Boolean;
    /// <summary>Formular ohne eigenen Vorfahren und ohne globale Variable.</summary>
    class function Create(const AUnitName, AClassName: string; AKind: TFormKind): TFormUnitSpec; static;
  end;

  TUnitTemplates = class
  public
    /// <summary>Name der Instanz bzw. Datei zum Klassennamen: TKundenForm wird KundenForm.</summary>
    class function InstanceName(const AClassName: string): string; static;
    /// <summary>Standard-Vorfahr der Art: TForm, TFrame, TDataModule.</summary>
    class function DefaultAncestor(AKind: TFormKind): string; static;
    /// <summary>Unit zu einem Formular nach ASpec.</summary>
    class function FormUnit(const ASpec: TFormUnitSpec; const ALineBreak: string): string; static;
    /// <summary>DFM zum Formular; AInherited für geerbte Formulare ("inherited" statt "object").</summary>
    class function FormDfm(const AClassName: string; AKind: TFormKind; AInherited: Boolean;
      const ALineBreak: string): string; static;
    /// <summary>Unit einer neuen Komponente mit published-Abschnitt und Register.</summary>
    class function ComponentUnit(const AUnitName, AClassName, AAncestor, AAncestorUnit, APalette: string;
      const ALineBreak: string): string; static;
    /// <summary>Edits für die .dpr: Eintrag im uses mit {Kommentar} und bei Formularen und
    /// Datenmodulen Application.CreateForm vor Application.Run. False ohne uses.</summary>
    class function ProgramEdits(const AText, AUnitName, AFileName, AClassName: string; AKind: TFormKind;
      out AEdits: TArray<TTextEdit>): Boolean; static;
    /// <summary>Edit für die .dpr: "AUnitName in 'AFileName'" am Ende des uses, ohne Formular (#274); in einer
    /// .dpk am Ende von contains (#299). False ohne Liste oder wenn die Unit dort schon steht.</summary>
    class function UnitProgramEdit(const AText, AUnitName, AFileName: string; out AEdit: TTextEdit): Boolean; static;
    /// <summary>Edit für die .dproj: DCCReference mit Form und gegebenenfalls DesignClass hinter
    /// dem letzten DCCReference, ohne solche vor der ersten BuildConfiguration (#297). False ohne beides.</summary>
    class function ProjectEdit(const AText, AFileName, AClassName: string; AKind: TFormKind;
      AWithForm: Boolean; out AEdit: TTextEdit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Projects.ProjectEdits,
  Atlas.Text.Lines;

const
  cFormUses = 'Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,' +
    '|  Vcl.Controls, Vcl.Forms, Vcl.Dialogs';
  cDataModuleUses = 'System.SysUtils, System.Classes';

{ TUnitTemplates }

class function TUnitTemplates.InstanceName(const AClassName: string): string;
begin
  if (Length(AClassName) > 1) and CharInSet(AClassName[1], ['T', 't']) then
  begin
    Result := Copy(AClassName, 2, MaxInt);
  end
  else
  begin
    Result := AClassName;
  end;
end;

class function TUnitTemplates.DefaultAncestor(AKind: TFormKind): string;
begin
  case AKind of
    TFormKind.Frame:
      Result := 'TFrame';
    TFormKind.DataModule:
      Result := 'TDataModule';
  else
    Result := 'TForm';
  end;
end;

{ TFormUnitSpec }

class function TFormUnitSpec.Create(const AUnitName, AClassName: string; AKind: TFormKind): TFormUnitSpec;
begin
  Result := Default(TFormUnitSpec);
  Result.UnitName := AUnitName;
  Result.ClassName := AClassName;
  Result.Kind := AKind;
end;

{ TUnitTemplates }

class function TUnitTemplates.FormUnit(const ASpec: TFormUnitSpec; const ALineBreak: string): string;
var
  mAncestor, mUsesList: string;
begin
  mAncestor := ASpec.Ancestor;
  if mAncestor = '' then
  begin
    mAncestor := DefaultAncestor(ASpec.Kind);
  end;
  if ASpec.Kind = TFormKind.DataModule then
  begin
    mUsesList := cDataModuleUses;
  end
  else
  begin
    mUsesList := StringReplace(cFormUses, '|', ALineBreak, []);
  end;
  if ASpec.AncestorUnit <> '' then
  begin
    mUsesList := mUsesList + ',' + ALineBreak + '  ' + ASpec.AncestorUnit;
  end;
  Result := 'unit ' + ASpec.UnitName + ';' + ALineBreak + ALineBreak +
    'interface' + ALineBreak + ALineBreak +
    'uses' + ALineBreak + '  ' + mUsesList + ';' + ALineBreak + ALineBreak +
    'type' + ALineBreak +
    Format('  %s = class(%s)', [ASpec.ClassName, mAncestor]) + ALineBreak +
    '  private' + ALineBreak + '    { Private-Deklarationen }' + ALineBreak +
    '  public' + ALineBreak + '    { Public-Deklarationen }' + ALineBreak +
    '  end;' + ALineBreak + ALineBreak;
  if ASpec.GlobalVariable then
  begin
    Result := Result + 'var' + ALineBreak +
      Format('  %s: %s;', [InstanceName(ASpec.ClassName), ASpec.ClassName]) + ALineBreak + ALineBreak;
  end;
  Result := Result + 'implementation' + ALineBreak + ALineBreak + '{$R *.dfm}' + ALineBreak + ALineBreak +
    'end.' + ALineBreak;
end;

class function TUnitTemplates.FormDfm(const AClassName: string; AKind: TFormKind; AInherited: Boolean;
  const ALineBreak: string): string;
var
  mName: string;
begin
  mName := InstanceName(AClassName);
  if AInherited then
  begin
    Result := Format('inherited %s: %s', [mName, AClassName]) + ALineBreak;
  end
  else
  begin
    Result := Format('object %s: %s', [mName, AClassName]) + ALineBreak;
  end;
  // Geerbte Formulare übernehmen alle Werte vom Vorfahren.
  if not AInherited then
    case AKind of
      TFormKind.Form:
        Result := Result + '  Left = 0' + ALineBreak + '  Top = 0' + ALineBreak +
          '  Caption = ' + QuotedStr(mName) + ALineBreak + '  ClientHeight = 441' + ALineBreak +
          '  ClientWidth = 624' + ALineBreak;
      TFormKind.Frame:
        Result := Result + '  Left = 0' + ALineBreak + '  Top = 0' + ALineBreak + '  Width = 640' + ALineBreak +
          '  Height = 480' + ALineBreak + '  TabOrder = 0' + ALineBreak;
      TFormKind.DataModule:
        Result := Result + '  Height = 480' + ALineBreak + '  Width = 640' + ALineBreak;
    end;
  Result := Result + 'end' + ALineBreak;
end;

class function TUnitTemplates.ComponentUnit(const AUnitName, AClassName, AAncestor, AAncestorUnit,
  APalette: string; const ALineBreak: string): string;
var
  mUsesList: string;
begin
  mUsesList := 'System.SysUtils, System.Classes';
  if AAncestorUnit <> '' then
  begin
    mUsesList := mUsesList + ', ' + AAncestorUnit;
  end;
  Result := 'unit ' + AUnitName + ';' + ALineBreak + ALineBreak +
    'interface' + ALineBreak + ALineBreak +
    'uses' + ALineBreak + '  ' + mUsesList + ';' + ALineBreak + ALineBreak +
    'type' + ALineBreak +
    Format('  %s = class(%s)', [AClassName, AAncestor]) + ALineBreak +
    '  private' + ALineBreak + '  protected' + ALineBreak + '  public' + ALineBreak + '  published' + ALineBreak +
    '  end;' + ALineBreak + ALineBreak +
    'procedure Register;' + ALineBreak + ALineBreak +
    'implementation' + ALineBreak + ALineBreak +
    'procedure Register;' + ALineBreak + 'begin' + ALineBreak +
    Format('  RegisterComponents(%s, [%s]);', [QuotedStr(APalette), AClassName]) + ALineBreak + 'end;' +
    ALineBreak + ALineBreak + 'end.' + ALineBreak;
end;

/// <summary>Index des Semikolons, das das erste uses abschließt; -1 ohne.</summary>
function UsesSemicolon(const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex, mNext: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].IsKeyword('uses') then
    begin
      for mNext := mIndex + 1 to High(ATokens) do
      begin
        if ATokens[mNext].IsSymbol(';') then
        begin
          Exit(mNext);
        end;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Kommentar hinter dem Eintrag in der .dpr: {Name}, {Name: TFrame} bzw. {Name: TDataModule}.</summary>
function ProgramComment(const AClassName: string; AKind: TFormKind): string;
begin
  case AKind of
    TFormKind.Frame:
      Result := Format('{%s: TFrame}', [TUnitTemplates.InstanceName(AClassName)]);
    TFormKind.DataModule:
      Result := Format('{%s: TDataModule}', [TUnitTemplates.InstanceName(AClassName)]);
  else
    Result := Format('{%s}', [TUnitTemplates.InstanceName(AClassName)]);
  end;
end;

/// <summary>Edit für Application.CreateForm vor Application.Run; False ohne Application.Run.</summary>
function CreateFormEdit(const ATokens: TArray<TPascalToken>; const AClassName, ALineBreak: string;
  out AEdit: TTextEdit): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(ATokens) - 2 do
  begin
    if SameText(ATokens[mIndex].Text, 'Application') and ATokens[mIndex + 1].IsSymbol('.') and
      SameText(ATokens[mIndex + 2].Text, 'Run') then
    begin
      AEdit := TTextEdit.Create(TTextRange.Create(ATokens[mIndex].StartPos, ATokens[mIndex].StartPos),
        Format('Application.CreateForm(%s, %s);%s%s', [AClassName, TUnitTemplates.InstanceName(AClassName),
        ALineBreak, StringOfChar(' ', ATokens[mIndex].StartPos.Character)]));
      Exit(True);
    end;
  end;
end;

class function TUnitTemplates.ProgramEdits(const AText, AUnitName, AFileName, AClassName: string;
  AKind: TFormKind; out AEdits: TArray<TTextEdit>): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mSemicolon: Integer;
  mLineBreak: string;
  mEdit: TTextEdit;
begin
  AEdits := nil;
  mLineBreak := TTextLines.LineBreakOf(AText);
  mTokens := TPascalLexer.Tokenize(AText);
  mSemicolon := UsesSemicolon(mTokens);
  if mSemicolon < 0 then
  begin
    Exit(False);
  end;
  AEdits := [TTextEdit.Create(TTextRange.Create(mTokens[mSemicolon].StartPos, mTokens[mSemicolon].StartPos),
    Format(',%s  %s in %s %s', [mLineBreak, AUnitName, QuotedStr(AFileName), ProgramComment(AClassName, AKind)]))];
  // Frames erzeugt die Anwendung nicht automatisch.
  if (AKind <> TFormKind.Frame) and CreateFormEdit(mTokens, AClassName, mLineBreak, mEdit) then
  begin
    AEdits := AEdits + [mEdit];
  end;
  Result := True;
end;

class function TUnitTemplates.UnitProgramEdit(const AText, AUnitName, AFileName: string;
  out AEdit: TTextEdit): Boolean;
begin
  Result := TProjectEdits.UnitProgramEdit(AText, AUnitName, AFileName, AEdit);
end;

class function TUnitTemplates.ProjectEdit(const AText, AFileName, AClassName: string; AKind: TFormKind;
  AWithForm: Boolean; out AEdit: TTextEdit): Boolean;
var
  mChildren: TArray<string>;
begin
  mChildren := nil;
  if AWithForm then
  begin
    mChildren := TArray<string>.Create(Format('<Form>%s</Form>', [TUnitTemplates.InstanceName(AClassName)]));
    if AKind <> TFormKind.Form then
    begin
      mChildren := mChildren + TArray<string>.Create('<FormType>dfm</FormType>',
        Format('<DesignClass>%s</DesignClass>', [TUnitTemplates.DefaultAncestor(AKind)]));
    end;
  end;
  Result := TProjectEdits.ReferenceEdit(AText, AFileName, mChildren, AEdit);
end;

end.
