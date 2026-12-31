/// <summary>Formulartext aus dem Designer, ohne VCL und Open Tools API: aktueller Stand eines offenen Formulars als
/// DFM-Text.</summary>
/// <remarks>
/// Formulartext aus dem Designer (#402), Teil ohne VCL und Open Tools API:
/// Bei offenem Formular liegt der aktuelle Stand im Designer, nicht in der
/// .dfm auf der Platte. Das Plugin streamt die Wurzelkomponente wie beim
/// Speichern (TWriter.WriteDescendent ohne Vorfahr) und wandelt das Ergebnis
/// mit ObjectBinaryToText in DFM-Text. Methodennamen von Ereignissen kennt im
/// Designer nur der Designer; sie kommen über AMethodName. FPC kennt
/// OnFindMethodName nicht und schreibt sie über OnWriteMethodProperty.
/// </remarks>
unit Atlas.Plugin.Forms.Text;

interface

uses
  System.SysUtils,
  System.Classes;

type
  TAtlasFormText = class
  public
    /// <summary>DFM-Text zu ARoot. AMethodName liefert den Namen eines Ereignis-Handlers ('' = unbekannt);
    /// nil: Namen aus den published-Methoden der Wurzel.</summary>
    class function Write(ARoot: TComponent; const AMethodName: TFunc<TMethod, string>): string; static;
    /// <summary>Hängt der Formulartext AText von einem Vorfahren ab (geerbtes Formular, eingebetteter Frame)? Der
    /// Stand aus dem Designer kennt nur ganze Komponenten und passt dann nicht an die Stelle der Datei.</summary>
    class function HasAncestor(const AText: string): Boolean; static;
  end;

implementation

uses
  {$IFDEF FPC}
  System.TypInfo,
  {$ENDIF}
  System.StrUtils;

type
  TMethodNamer = class
  private
    FMethodName: TFunc<TMethod, string>;
  public
    procedure FindMethodName(Writer: TWriter; AMethod: TMethod; var AName: string);
    {$IFDEF FPC}
    procedure WriteMethodProperty(Writer: TWriter; Instance: TPersistent; PropInfo: PPropInfo;
      const MethodValue, DefMethodValue: TMethod; var Handled: Boolean);
    {$ENDIF}
  end;

{ TMethodNamer }

procedure TMethodNamer.FindMethodName(Writer: TWriter; AMethod: TMethod; var AName: string);
begin
  if Assigned(FMethodName) then
  begin
    AName := FMethodName(AMethod);
  end;
end;

{$IFDEF FPC}
procedure TMethodNamer.WriteMethodProperty(Writer: TWriter; Instance: TPersistent; PropInfo: PPropInfo;
  const MethodValue, DefMethodValue: TMethod; var Handled: Boolean);
var
  mName: string;
begin
  Handled := True;
  if MethodValue.Code = DefMethodValue.Code then
  begin
    Exit;
  end;
  mName := '';
  FindMethodName(Writer, MethodValue, mName);
  if (mName = '') and Assigned(MethodValue.Code) then
  begin
    Exit;
  end;
  Writer.Driver.BeginProperty(Writer.PropertyPath + PropInfo^.Name);
  Writer.Driver.WriteMethodName(mName);
  Writer.Driver.EndProperty;
end;

{$ENDIF}
{ TAtlasFormText }

class function TAtlasFormText.Write(ARoot: TComponent; const AMethodName: TFunc<TMethod, string>): string;
const
  cWriterBufferSize = 4096;
var
  mBinary: TMemoryStream;
  mText: TStringStream;
  mWriter: TWriter;
  mNamer: TMethodNamer;
begin
  mBinary := nil;
  mText := nil;
  mNamer := nil;
  try
    mBinary := TMemoryStream.Create;
    mText := TStringStream.Create('', TEncoding.UTF8);
    mNamer := TMethodNamer.Create;
    mNamer.FMethodName := AMethodName;
    mWriter := TWriter.Create(mBinary, cWriterBufferSize);
    try
      if Assigned(AMethodName) then
      begin
        {$IFDEF FPC}
        mWriter.OnWriteMethodProperty := mNamer.WriteMethodProperty;
        {$ELSE}
        mWriter.OnFindMethodName := mNamer.FindMethodName;
        {$ENDIF}
      end;
      mWriter.WriteDescendent(ARoot, nil);
    finally
      // Erst das Freigeben schreibt den Puffer in den Stream.
      mWriter.Free;
    end;
    mBinary.Position := 0;
    ObjectBinaryToText(mBinary, mText);
    Result := mText.DataString;
  finally
    mNamer.Free;
    mText.Free;
    mBinary.Free;
  end;
end;

class function TAtlasFormText.HasAncestor(const AText: string): Boolean;
const
  cInherited = 'inherited ';
  cInline = 'inline ';
var
  mLine, mStart: string;
begin
  Result := False;
  for mLine in AText.Split([#10]) do
  begin
    mStart := mLine.TrimLeft;
    Result := Result or StartsText(cInherited, mStart) or StartsText(cInline, mStart);
  end;
end;

end.
