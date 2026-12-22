import json
import urllib.error
import urllib.parse
import urllib.request
import os
import boto3
import uuid

s3 = boto3.client('s3')

def lambda_handler(event, context):
    target_url = os.environ['SPRING_BOOT_URL']
    
    # 1. Extract bucket and object key from the S3 event
    bucket = event['Records'][0]['s3']['bucket']['name']
    key = urllib.parse.unquote_plus(event['Records'][0]['s3']['object']['key'], encoding='utf-8')
    
    # 2. Download the file from S3 into memory
    response = s3.get_object(Bucket=bucket, Key=key)
    file_content = response['Body'].read()
    content_type = response.get('ContentType', 'application/octet-stream')
    filename = os.path.basename(key)
    
    # 3. Construct a multipart/form-data HTTP POST payload
    boundary = uuid.uuid4().hex
    body = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="{filename}"\r\n'
        f"Content-Type: {content_type}\r\n\r\n"
    ).encode('utf-8') + file_content + f"\r\n--{boundary}--\r\n".encode('utf-8')

    headers = {
        'Content-Type': f'multipart/form-data; boundary={boundary}',
        'Content-Length': str(len(body))
    }
    jwt_token = os.environ.get('SPRING_BOOT_JWT_TOKEN', '').strip()
    if not jwt_token:
        raise RuntimeError('SPRING_BOOT_JWT_TOKEN is not configured')
    if jwt_token.lower().startswith('bearer '):
        jwt_token = jwt_token[7:].strip()
    headers['Authorization'] = f'Bearer {jwt_token}'

    # 4. Send the POST request to your local Spring Boot app
    req = urllib.request.Request(target_url, data=body, headers=headers, method='POST')
    try:
        with urllib.request.urlopen(req, timeout=15) as res:
            res_body = res.read().decode('utf-8')
            print(f"Successfully posted {filename}. Spring Boot response: {res_body}")
            return {'statusCode': res.getcode(), 'body': res_body}
    except urllib.error.HTTPError as e:
        error_body = e.read().decode('utf-8', errors='replace')
        # Keep diagnostics bounded and never include request headers (which contain the JWT).
        print(
            f"Spring Boot returned HTTP {e.code} {e.reason} for {filename}; "
            f"WWW-Authenticate={e.headers.get('WWW-Authenticate', '<not provided>')}; "
            f"response body={error_body[:2000]}"
        )
        raise
    except Exception as e:
        print(f"Failed to send file to Spring Boot: {str(e)}")
        raise
