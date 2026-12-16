import io

import urllib3
from minio import  Minio

from src.core.config import get_settings
from loguru import logger


# 获取配置
settings = get_settings()

# 自定义 HTTP 客户端：设置较短的连接/读取超时并禁用重试。
# 免 Docker 启动方案并不会启动 MinIO，若使用默认配置，连接一个不存在的
# MinIO 地址会长时间重试/阻塞，拖垮 FastAPI 的 startup（/health 无响应），
# 进而导致 start.bat 等待就绪超时、无法自动打开登录页。这里让检查快速失败，
# 由 lifespan 中的 try/except 兜底，保证后端可以正常启动。
_http_client = urllib3.PoolManager(
    timeout=urllib3.Timeout(connect=2.0, read=3.0),
    retries=urllib3.Retry(total=0, connect=0, read=0),
)

# 创建 MinIO 客户端
_minio_client = Minio(
    settings.MINIO_ENDPOINT,
    access_key=settings.MINIO_ACCESS_KEY,
    secret_key=settings.MINIO_SECRET_KEY,
    secure=settings.MINIO_SECURE,
    http_client=_http_client,
)

# 暴露 MinIO 客户端实例
def get_minio_client() -> Minio:
    """
    FastAPI Depends 注入用。
    直接返回模块级别的 MinIO 客户端实例，不需要每次创建新实例。
    """
    return _minio_client


# 保证桶的存在，如果不存在则创建； 再项目的启动周期中调用
def ensure_bucket_exists() -> None:
    """
    确保桶的存在，如果不存在则创建。
    """
    b = _minio_client.bucket_exists(settings.MINIO_BUCKET)
    logger.info(f"检查桶 {settings.MINIO_BUCKET} 是否存在：{b}")
    if not b:
        _minio_client.make_bucket(bucket_name=settings.MINIO_BUCKET)


# 上传文件到 MinIO 桶； 接受文件流和文件名作为参数
def upload_file(object_name: str, data: bytes,
                content_type: str = "application/octet-stream") -> str:
    """
    上传文件到 MinIO 桶。

    :param object_name: 文件名，用于在 MinIO 桶中唯一标识文件。
    :param data: 文件流数据。
    :param content_type: 文件内容类型，默认值为 "application/octet-stream"。
    :return: 文件名
    """
    # ensure_bucket_exists()   项目启动时调用，确保桶的存在

    _minio_client.put_object(bucket_name=settings.MINIO_BUCKET,
                             object_name=object_name,
                             data=io.BytesIO(data),
                             content_type=content_type,
                             length=len(data))

    return object_name



def download_file(object_name: str) -> bytes:
    """
    从 MinIO 桶下载文件。

    :param object_name: 文件名，用于在 MinIO 桶中唯一标识文件。
    :return: None
    """

    resp = _minio_client.get_object(bucket_name=settings.MINIO_BUCKET,
                             object_name=object_name)

    try:
        return resp.read()
    except Exception as e:
        logger.error(f"下载文件 {object_name} 失败：{e}")
        raise e
    finally:
        resp.close() # 关闭响应流
        resp.release_conn() # 释放连接


def delete_object(object_name: str) -> None:
    """
    删除 MinIO 桶中的文件。
    :param object_name: 文件名，用于在 MinIO 桶中唯一标识文件。
    :return: None
    """

    _minio_client.remove_object(bucket_name=settings.MINIO_BUCKET,
                             object_name=object_name)
    logger.info(f"删除文件 {object_name} 成功")
